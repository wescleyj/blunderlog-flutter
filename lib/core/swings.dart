/// A partida como curva: a chance de vencer lance a lance e as maiores viradas.
library;

import 'dart:math';

import 'classify.dart';
import 'models.dart';
import 'pgn.dart';

const maxSwings = 5;

/// Uma virada: erro seu ou do oponente. [ply] é o meio-lance em que aconteceu.
class Swing {
  const Swing(this.ply, this.size, {required this.mine, this.used = false});
  final int ply;
  final double size; // quanto a chance mudou
  final bool mine;
  final bool used; // erro do oponente que você aproveitou
}

class Timeline {
  Timeline._(this.chance, this.swings, this.phases, this.moves);

  /// `chance[i]` é a sua chance depois de `i` meios-lances.
  final List<double> chance;
  final List<Swing> swings; // seus erros e os maiores do oponente, em ordem de jogo
  final Map<String, int> phases; // onde o meio-jogo e o final começam
  final List<PlayedMove> moves;

  static Timeline? of(Game game) {
    if (game.moves.isEmpty) return null;
    var played = const <PlayedMove>[];
    try {
      played = readMoves(game.pgn, game.baseSeconds, game.increment);
    } on Exception {
      // Sem o PGN a curva continua; só as posições do oponente ficam de fora.
    }
    final known = <int, double>{};
    for (final move in game.moves) {
      known[move.ply] = move.winBefore;
      known[move.ply + 1] = move.winAfter;
    }
    final last = known.keys.reduce((a, b) => a > b ? a : b);
    var value = game.moves.first.winBefore;
    final chance = [for (var i = 0; i <= last; i++) value = known[i] ?? value];

    final found = <Swing>[];
    for (var i = 0; i < game.moves.length; i++) {
      final move = game.moves[i];
      if (move.isError) found.add(Swing(move.ply, move.loss, mine: true));
      if (i + 1 < game.moves.length) {
        final next = game.moves[i + 1];
        final gain = next.winBefore - move.winAfter;
        if (next.ply == move.ply + 2 && gain >= mistake) {
          found.add(Swing(move.ply + 1, gain, mine: false, used: next.loss < mistake));
        }
      }
    }
    // Todos os seus erros aparecem; os do oponente só completam o que sobrar.
    final theirs = found.where((s) => !s.mine).toList()..sort((a, b) => b.size.compareTo(a.size));
    final mine = found.where((s) => s.mine).toList();
    final swings = [...mine, ...theirs.take(max(0, maxSwings - mine.length))]
      ..sort((a, b) => a.ply.compareTo(b.ply));

    final phases = <String, int>{};
    for (final move in game.moves) {
      if (move.phase != 'opening') phases.putIfAbsent(move.phase, () => move.ply);
    }
    return Timeline._(chance, swings, phases, played);
  }
}
