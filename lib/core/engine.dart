/// Conversa com o Stockfish (protocolo UCI) e avaliação em chance de vitória.
library;

import 'dart:async';
import 'dart:math';

import 'package:dartchess/dartchess.dart';

import 'board.dart';
import 'l10n.dart';

/// Teto por posição: um motor travado não pode prender a fila para sempre.
const maxMilliseconds = 20000;

/// Sempre do ponto de vista das brancas.
class Evaluation {
  const Evaluation(this.whiteWin, [this.whiteMate, this.line = const []]);

  final double whiteWin; // 0 a 100
  final int? whiteMate; // >0: brancas dão mate em N; <0: pretas
  final List<String> line; // UCI

  double winFor(Side side) => side == Side.white ? whiteWin : 100 - whiteWin;
  int? mateFor(Side side) =>
      whiteMate == null ? null : (side == Side.white ? whiteMate : -whiteMate!);
}

/// Curva do Lichess que converte a vantagem do motor em chance de vitória.
double winChance(int centipawns) => 50 + 50 * (2 / (1 + exp(-0.00368208 * centipawns)) - 1);

/// Só o necessário de um motor UCI: mandar uma linha e ouvir as respostas.
abstract class UciChannel {
  void send(String line);
  Stream<String> get lines; // broadcast
  Future<void> close();
}

class EngineError implements Exception {
  EngineError(this.message);
  final String message;
  @override
  String toString() => message;
}

class Engine {
  Engine(this._channel);

  final UciChannel _channel;

  Future<void> start({int hashMb = 64, int threads = 1}) async {
    await _until('uci', 'uciok');
    _threads = threads;
    _channel.send('setoption name Threads value $threads');
    _channel.send('setoption name Hash value $hashMb');
    await newGame();
  }

  Future<void> newGame() async {
    _channel.send('ucinewgame');
    await _until('isready', 'readyok');
  }

  Future<void> close() => _channel.close();

  int _threads = 1;

  /// Modo econômico: metade dos núcleos. A conta de nós por posição não muda, só o tempo.
  void economy(bool on) =>
      _channel.send('setoption name Threads value ${on ? max(1, _threads ~/ 2) : _threads}');

  Future<Evaluation> evaluate(Position pos, int nodes) async {
    if (pos.isGameOver) return _over(pos);
    return (await _search(pos, 'go nodes $nodes movetime $maxMilliseconds')).first;
  }

  /// Avaliação de quem só olha poucos lances à frente.
  Future<Evaluation> shallow(Position pos, int depth) async {
    if (pos.isGameOver) return _over(pos);
    return (await _search(pos, 'go depth $depth movetime $maxMilliseconds')).first;
  }

  /// Os melhores lances da posição, do melhor ao pior.
  Future<List<Evaluation>> candidates(Position pos, int nodes, int count) async {
    _channel.send('setoption name MultiPV value $count');
    try {
      return await _search(pos, 'go nodes $nodes movetime $maxMilliseconds');
    } finally {
      _channel.send('setoption name MultiPV value 1');
    }
  }

  Evaluation _over(Position pos) {
    final winner = pos.outcome?.winner;
    if (winner == null) return const Evaluation(50);
    return Evaluation(winner == Side.white ? 100 : 0);
  }

  Future<void> _until(String command, String answer) async {
    final done = _channel.lines.firstWhere((l) => l.trim() == answer);
    _channel.send(command);
    await done.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        throw EngineError(tr('O Stockfish não respondeu.', "Stockfish did not answer."));
      },
    );
  }

  Future<List<Evaluation>> _search(Position pos, String go) async {
    final found = <int, Evaluation>{};
    final done = Completer<void>();
    final subscription = _channel.lines.listen((line) {
      if (line.startsWith('bestmove')) {
        if (!done.isCompleted) done.complete();
      } else {
        final info = parseInfo(line, pos.turn);
        if (info != null) found[info.$1] = _keepLine(found[info.$1], info.$2, line);
      }
    });
    try {
      _channel.send('position fen ${pos.fen}');
      _channel.send(go);
      await done.future.timeout(const Duration(milliseconds: maxMilliseconds + 10000));
    } on TimeoutException {
      throw EngineError(tr('O Stockfish demorou demais.', "Stockfish took too long."));
    } finally {
      await subscription.cancel();
    }
    if (found.isEmpty)
      throw EngineError(
        tr('O Stockfish não avaliou a posição.', "Stockfish couldn't evaluate the position."),
      );
    return [for (final key in found.keys.toList()..sort()) found[key]!];
  }
}

/// A busca que para no meio deixa um placar parcial (lowerbound ou upperbound) com a linha
/// cortada em um ou dois lances. Vale o placar novo, com a linha inteira de antes se o
/// primeiro lance é o mesmo: é por ela que se vê o castigo.
Evaluation _keepLine(Evaluation? old, Evaluation fresh, String info) {
  if (old == null ||
      !info.contains('bound ') ||
      fresh.line.isEmpty ||
      fresh.line.length >= old.line.length ||
      fresh.line.first != old.line.first) {
    return fresh;
  }
  return Evaluation(fresh.whiteWin, fresh.whiteMate, old.line);
}

/// Lê uma linha "info ... score cp 30 ... pv e2e4 e7e5". O placar vem de quem vai jogar.
(int, Evaluation)? parseInfo(String text, Side turn) {
  if (!text.startsWith('info ')) return null;
  final words = text.split(' ');
  final at = words.indexOf('score');
  if (at < 0 || at + 2 >= words.length) return null;
  final value = int.tryParse(words[at + 2]);
  if (value == null) return null;
  final sign = turn == Side.white ? 1 : -1;
  final pv = words.indexOf('pv');
  final line = pv < 0
      ? const <String>[]
      : words.sublist(pv + 1).where((w) => w.isNotEmpty).toList();
  final multipv = words.indexOf('multipv');
  final index = multipv < 0 ? 1 : int.tryParse(words[multipv + 1]) ?? 1;
  if (words[at + 1] == 'mate') {
    // "mate 0" só aparece em posição já encerrada.
    final mate = value * sign;
    return (index, Evaluation(mate > 0 ? 100 : 0, mate, line));
  }
  return (index, Evaluation(winChance(value * sign), null, line));
}

/// Variação do material de [side] ao longo da linha, medida numa posição calma.
int material(Position pos, Side side) {
  var sum = 0;
  for (final entry in values.entries) {
    sum +=
        entry.value *
        (pos.board.piecesOf(side, entry.key).size -
            pos.board.piecesOf(side.opposite, entry.key).size);
  }
  return sum;
}
