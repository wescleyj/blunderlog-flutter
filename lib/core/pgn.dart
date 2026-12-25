/// Leitura do PGN: cada lance com a posição antes dele e o relógio.
library;

import 'package:dartchess/dartchess.dart';

const maxPgnChars = 100000;
const maxPlies = 1000;

class PlayedMove {
  PlayedMove(this.ply, this.pos, this.move, this.clockBefore, this.secondsSpent);

  final int ply;
  final Position pos; // antes do lance
  final NormalMove move;
  final double? clockBefore, secondsSpent;
}

List<PlayedMove> readMoves(String pgn, int? baseSeconds, int increment) {
  if (pgn.length > maxPgnChars) throw const FormatException('PGN grande demais');
  final game = PgnGame.parsePgn(pgn);
  var pos = PgnGame.startingPosition(game.headers);
  final start = baseSeconds == null || baseSeconds == 0 ? null : baseSeconds.toDouble();
  final clocks = <Side, double?>{Side.white: start, Side.black: start};
  final moves = <PlayedMove>[];
  for (final node in game.moves.mainline()) {
    if (moves.length >= maxPlies) throw const FormatException('Partida longa demais');
    final move = pos.parseSan(node.san);
    if (move is! NormalMove) throw FormatException('PGN inválido: ${node.san}');
    final side = pos.turn;
    final before = clocks[side];
    // [%clk] traz o relógio depois do lance; o que importa é quanto havia ao pensar nele.
    double? after;
    if (start != null) {
      for (final text in node.comments ?? const <String>[]) {
        final clock = PgnComment.fromPgn(text).clock;
        if (clock != null) after = clock.inMilliseconds / 1000;
      }
    }
    double? spent;
    if (before != null && after != null) {
      spent = before + increment - after;
      if (spent < 0) spent = 0;
    }
    moves.add(PlayedMove(moves.length, pos, move, before, spent));
    clocks[side] = after;
    pos = pos.playUnchecked(move);
  }
  return moves;
}
