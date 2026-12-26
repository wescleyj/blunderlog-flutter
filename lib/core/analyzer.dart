/// Analisa uma partida e escolhe o que ensinar ao alcance de quem joga.
library;

import 'dart:math';

import 'package:dartchess/dartchess.dart' hide Move;

import 'board.dart';
import 'classify.dart' as classify;
import 'diagnose.dart';
import 'engine.dart';
import 'models.dart';
import 'pgn.dart';

const minPlies = 10;
const shallowDepth = 8; // meios-lances: cerca de quatro lances de cada lado
const candidateCount = 4;

/// Nós por posição: (primeira olhada, segunda olhada nos lances suspeitos).
typedef Effort = (int, int);

/// A chance de uma pessoa fazer cada lance, dadas as posições da partida até aqui (ver maia.dart).
typedef Human = Future<Map<String, double>> Function(List<Position> history);

/// No celular: menos nós que no computador, para a análise não levar a noite toda.
const Effort quickEffort = (100000, 400000);
const Effort deepEffort = (400000, 1500000);

/// Preenche `game.moves` e o estado. [between] roda antes de cada lance (pausa e progresso).
Future<void> analyzeGame(
  Game game,
  Engine engine, {
  required Effort effort,
  Future<void> Function()? between,
  Human? human,
}) async {
  final List<PlayedMove> played;
  try {
    played = readMoves(game.pgn, game.baseSeconds, game.increment);
  } on FormatException {
    game.status = GameStatus.failed;
    return;
  }
  if (played.length < minPlies) {
    game.status = GameStatus.skipped;
    return;
  }
  final me = game.color == 'white' ? Side.white : Side.black;
  await engine.newGame();
  final moves = <Move>[];
  for (final item in played) {
    if (item.pos.turn != me) continue;
    await between?.call();
    moves.add(
      await analyzeMove(
        item,
        engine,
        effort,
        human: human,
        history: [for (final earlier in played.take(item.ply + 1)) earlier.pos],
      ),
    );
  }
  game.moves = moves;
  game.status = GameStatus.done;
}

Future<Move> analyzeMove(
  PlayedMove item,
  Engine engine,
  Effort effort, {
  Human? human,
  List<Position> history = const [],
}) async {
  final (nodes, deep) = effort;
  final pos = item.pos;
  final me = pos.turn;
  final after = pos.playUnchecked(item.move);
  final uci = uciOf(pos, item.move);

  double lossOf(Evaluation a, Evaluation b) {
    if (a.line.isNotEmpty && a.line.first == uci) return 0;
    final loss = a.winFor(me) - b.winFor(me);
    return loss > 0 ? loss : 0;
  }

  var before = await engine.evaluate(pos, nodes);
  var reply = await engine.evaluate(after, nodes);
  var loss = lossOf(before, reply);
  if (loss >= classify.inaccuracy) {
    // Um lance suspeito merece uma segunda olhada, mais funda, antes de virar "erro".
    before = await engine.evaluate(pos, deep);
    reply = await engine.evaluate(after, deep);
    loss = lossOf(before, reply);
  }

  // Aqui só se mede. Julgar é com `diagnose`, que pode ser refeito sem o motor.
  final keep = loss >= rawFloor;
  if (keep) reply = await complete(engine, after, reply, deep);
  var shown = before;
  double? shallow;
  if (loss >= teachFloor) {
    shown = await recommend(engine, pos, before, deep, uci, human: human, history: history);
    shown = await complete(engine, pos, shown, deep);
    shallow = await shallowLoss(engine, pos, after);
  }
  final raw = (
    fen: pos.fen,
    uci: uci,
    phase: classify.phase(pos),
    winBefore: before.winFor(me),
    winAfter: reply.winFor(me),
    loss: loss,
    mateBefore: before.mateFor(me),
    mateAfter: reply.mateFor(me),
    shallowLoss: shallow,
    bestLine: keep ? shown.line.take(classify.rawPlies).toList() : const <String>[],
    replyLine: keep ? reply.line.take(classify.rawPlies).toList() : const <String>[],
  );
  return Move.diagnosed(item.ply, raw, item.clockBefore, item.secondsSpent);
}

/// A busca pode parar logo ao achar um lance novo, com a linha de um ou dois lances só: sem o
/// resto não dá para ver o que se ganha ou perde. Aí pergunta o que vem depois do primeiro.
Future<Evaluation> complete(Engine engine, Position pos, Evaluation found, int nodes) async {
  if (found.whiteMate != null || found.line.isEmpty || found.line.length >= classify.linePlies) {
    return found;
  }
  final first = parseUci(pos, found.line.first);
  if (first == null) return found;
  final next = pos.playUnchecked(first);
  if (next.isGameOver) return found;
  final rest = (await engine.evaluate(next, nodes)).line;
  if (rest.length + 1 <= found.line.length) return found;
  return Evaluation(found.whiteWin, found.whiteMate, [found.line.first, ...rest]);
}

/// Quanto o lance parece custar para quem só olha poucos lances à frente.
Future<double> shallowLoss(Engine engine, Position pos, Position after) async {
  final me = pos.turn;
  final a = await engine.shallow(pos, shallowDepth);
  final b = await engine.shallow(after, shallowDepth);
  return a.winFor(me) - b.winFor(me);
}

/// O lance a ensinar: tão bom quanto o melhor (até 5 pontos) e o mais fácil de enxergar.
/// Com [human], o mais fácil é o que uma pessoa mais faria; sem ele, vale a busca rasa.
Future<Evaluation> recommend(
  Engine engine,
  Position pos,
  Evaluation best,
  int nodes,
  String played, {
  Human? human,
  List<Position> history = const [],
}) async {
  final me = pos.turn;
  final options = await engine.candidates(pos, nodes, candidateCount);
  // As duas buscas podem discordar: "tão bom quanto" é em relação à mais otimista.
  final highest = max(best.winFor(me), options.first.winFor(me));
  // Havendo mate curto, só vale ensinar lance que também dá mate: a curva de chance de
  // vitória não separa o mate de uma posição apenas ganha.
  final mate = best.mateFor(me) ?? options.first.mateFor(me);
  final mating = mate != null && mate > 0 && mate <= classify.mateHorizon;
  final close = [
    for (final option in options)
      // A busca oscila: o lance que você errou nunca pode voltar como recomendação.
      if (option.line.isNotEmpty &&
          option.line.first != played &&
          highest - option.winFor(me) < classify.inaccuracy &&
          (!mating || (option.mateFor(me) ?? 0) > 0) &&
          parseUci(pos, option.line.first) != null)
        option,
  ];
  if (close.length < 2) return close.isEmpty ? best : close.first;

  if (human != null) {
    try {
      final chances = await human(history.isEmpty ? [pos] : history);
      double chance(Evaluation option) =>
          chances[uciOf(pos, parseUci(pos, option.line.first)!)] ?? 0;
      // No empate fica o que vem antes, que é o melhor para o motor.
      return close.reduce((a, b) => chance(b) > chance(a) ? b : a);
    } catch (_) {
      // Sem a rede (falta de memória, por exemplo) a partida não falha: segue a busca rasa.
    }
  }

  // Sem sacrifício primeiro; depois o que a busca rasa já aprova; no empate, o do motor.
  Evaluation? chosen;
  var top = (0, 0, 0);
  for (var rank = 0; rank < close.length; rank++) {
    final option = close[rank];
    final next = pos.playUnchecked(parseUci(pos, option.line.first)!);
    final sacrifice = classify.lineGain(pos, option.line.take(4).toList(), me) < 0;
    final seen = (await engine.shallow(next, shallowDepth)).winFor(me);
    final ease = (sacrifice ? 0 : 1, (seen / classify.inaccuracy).round(), -rank);
    if (chosen == null || _greater(ease, top)) {
      chosen = option;
      top = ease;
    }
  }
  return chosen!;
}

bool _greater((int, int, int) a, (int, int, int) b) {
  if (a.$1 != b.$1) return a.$1 > b.$1;
  if (a.$2 != b.$2) return a.$2 > b.$2;
  return a.$3 > b.$3;
}
