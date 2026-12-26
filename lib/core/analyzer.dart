/// Analisa uma partida: o mesmo que backend/games/analysis.py e practical.py.
library;

import 'package:dartchess/dartchess.dart' hide Move;

import 'board.dart';
import 'classify.dart' as classify;
import 'engine.dart';
import 'models.dart';
import 'pgn.dart';

const minPlies = 10;
const shallowDepth = 8; // meios-lances: cerca de quatro lances de cada lado
const candidateCount = 4;

/// Nós por posição: (primeira olhada, segunda olhada nos lances suspeitos).
typedef Effort = (int, int);

/// No celular: menos nós que no computador, para a análise não levar a noite toda.
const Effort quickEffort = (100000, 400000);
const Effort deepEffort = (400000, 1500000);

/// Preenche `game.moves` e o estado. [between] roda antes de cada lance (pausa e progresso).
Future<void> analyzeGame(
  Game game,
  Engine engine, {
  required Effort effort,
  Future<void> Function()? between,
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
    moves.add(await analyzeMove(item, engine, effort));
  }
  game.moves = moves;
  game.status = GameStatus.done;
}

Future<Move> analyzeMove(PlayedMove item, Engine engine, Effort effort) async {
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

  final gamePhase = classify.phase(pos);
  var level = classify.severity(loss);
  classify.Kind found = (name: '', detail: const {});
  var shown = before;
  if (level.isNotEmpty) {
    final counts = level != 'inaccuracy';
    if (counts) shown = await recommend(engine, pos, before, deep, uci);
    found = classify.kind(pos, item.move, shown, reply, gamePhase);
    final obvious = found.name == 'hung_piece' || found.name == 'allowed_mate';
    if (counts && !obvious && await shallowLoss(engine, pos, after) < classify.inaccuracy) {
      // Só um cálculo longo enxerga este erro: anota, mas não vira lição.
      level = 'inaccuracy';
    }
  }
  return Move(
    ply: item.ply,
    fen: pos.fen,
    uci: uci,
    phase: gamePhase,
    clockBefore: item.clockBefore,
    secondsSpent: item.secondsSpent,
    winBefore: before.winFor(me),
    winAfter: reply.winFor(me),
    loss: loss,
    severity: level,
    kind: found.name,
    detail: found.detail,
    bestLine: level.isEmpty ? const [] : shown.line.take(classify.linePlies).toList(),
    replyLine: level.isEmpty ? const [] : reply.line.take(classify.linePlies).toList(),
  );
}

/// Quanto o lance parece custar para quem só olha poucos lances à frente.
Future<double> shallowLoss(Engine engine, Position pos, Position after) async {
  final me = pos.turn;
  final a = await engine.shallow(pos, shallowDepth);
  final b = await engine.shallow(after, shallowDepth);
  return a.winFor(me) - b.winFor(me);
}

/// O lance a ensinar: tão bom quanto o melhor (até 5 pontos) e o mais fácil de enxergar.
Future<Evaluation> recommend(
  Engine engine,
  Position pos,
  Evaluation best,
  int nodes,
  String played,
) async {
  final me = pos.turn;
  final close = [
    for (final option in await engine.candidates(pos, nodes, candidateCount))
      // A busca oscila: o lance que você errou nunca pode voltar como recomendação.
      if (option.line.isNotEmpty &&
          option.line.first != played &&
          best.winFor(me) - option.winFor(me) < classify.inaccuracy &&
          parseUci(pos, option.line.first) != null)
        option,
  ];
  if (close.length < 2) return close.isEmpty ? best : close.first;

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
