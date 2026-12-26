/// Classifica um lance ruim: gravidade, fase da partida e tipo de erro.
///
/// O mesmo que backend/games/classify.py. O tipo sai de regras simples sobre a linha do
/// Stockfish, na ordem do que ensina mais: mate, peça pendurada, tática sofrida, tática
/// perdida e, sem ganho material, o tipo de posição.
library;

import 'dart:math';

import 'package:dartchess/dartchess.dart';

import 'board.dart';
import 'engine.dart';

const inaccuracy = 5.0, mistake = 10.0, blunder = 15.0; // pontos de chance de vitória
const materialGain = 2; // ao menos uma peça menor ou a qualidade
const mateHorizon = 5;
const linePlies = 5; // até três lances seus: o que dá para calcular na partida

typedef Kind = ({String name, Map<String, dynamic> detail});

Kind _kind(String name, [Map<String, dynamic> detail = const {}]) => (name: name, detail: detail);

String severity(double loss) {
  if (loss >= blunder) return 'blunder';
  if (loss >= mistake) return 'mistake';
  if (loss >= inaccuracy) return 'inaccuracy';
  return '';
}

/// Final: até 6 peças além de reis e peões. Abertura: até o lance 10, com mais de 10.
String phase(Position pos) {
  final pieces = pos.board.occupied.diff(pos.board.pawns).diff(pos.board.kings).size;
  if (pieces <= 6) return 'endgame';
  if (pos.fullmoves <= 10 && pieces > 10) return 'opening';
  return 'middlegame';
}

Kind kind(Position pos, NormalMove played, Evaluation before, Evaluation after, String gamePhase) {
  final me = pos.turn;
  final next = pos.playUnchecked(played);

  final mateAgainst = next.isGameOver ? null : after.mateFor(me.opposite);
  if (mateAgainst != null &&
      mateAgainst > 0 &&
      mateAgainst <= mateHorizon &&
      !_mated(before, me.opposite)) {
    return _kind('allowed_mate', {'mate_in': mateAgainst});
  }
  final mateForMe = before.mateFor(me);
  if (mateForMe != null && mateForMe > 0 && mateForMe <= mateHorizon && !_mated(after, me)) {
    return _kind('missed_mate', {'mate_in': mateForMe});
  }

  final captured = capturedValue(pos, played);
  final reply = after.line.isEmpty ? null : parseUci(next, after.line.first);
  if (reply != null) {
    if (captured - exchangeGain(next, reply) <= -materialGain) {
      final square = reply.to;
      return _kind('hung_piece', {
        'piece': roleName(next.board.roleAt(square) ?? Role.pawn),
        'square': square.name,
        'moved_there': square == played.to,
      });
    }
    if (captured + lineGain(next, after.line, me) <= -materialGain) {
      final targets = forkTargets(next, reply);
      return targets.length >= 2
          ? _kind('allowed_fork', {'targets': targets})
          : _kind('allowed_tactic');
    }
  }

  final best = before.line.isEmpty ? null : parseUci(pos, before.line.first);
  if (best != null) {
    if (exchangeGain(pos, best) >= materialGain) {
      return _kind('missed_capture', {
        'piece': roleName(pos.board.roleAt(best.to) ?? Role.pawn),
        'square': best.to.name,
      });
    }
    if (lineGain(pos, before.line, me) >= materialGain) return _kind('missed_tactic');
  }

  if (gamePhase == 'endgame') return _kind('endgame_technique');
  if (weakensKing(pos, played)) return _kind('king_safety');
  if (gamePhase == 'opening') return _kind('opening_principles');
  return _kind('positional');
}

bool _mated(Evaluation evaluation, Side side) {
  final mate = evaluation.mateFor(side);
  return mate != null && mate > 0;
}

int capturedValue(Position pos, NormalMove move) {
  if (isEnPassant(pos, move)) return 1;
  if (!isCapture(pos, move)) return 0;
  return values[pos.board.roleAt(move.to)] ?? 0;
}

/// Quanto a captura rende depois de todas as trocas na mesma casa. Zero se não for captura.
int exchangeGain(Position pos, NormalMove move) {
  if (!isCapture(pos, move)) return 0;
  var gain = capturedValue(pos, move);
  if (move.promotion != null) gain += values[move.promotion]! - 1;
  return gain - _bestRecapture(pos.playUnchecked(move), move.to);
}

int _bestRecapture(Position pos, Square square) {
  NormalMove? cheapest;
  var price = 1000;
  for (final move in legalMoves(pos)) {
    if (move.to != square) continue;
    final value = values[pos.board.roleAt(move.from)] ?? 100;
    if (value < price) {
      cheapest = move;
      price = value;
    }
  }
  return cheapest == null ? 0 : max(0, exchangeGain(pos, cheapest));
}

/// Variação do material de [side] ao longo da linha, medida numa posição calma.
int lineGain(Position pos, List<String> line, Side side) {
  final start = material(pos, side);
  var gain = 0;
  final ucis = line.take(linePlies).toList();
  for (var i = 0; i < ucis.length; i++) {
    final move = parseUci(pos, ucis[i]);
    if (move == null) break;
    pos = pos.playUnchecked(move);
    // No meio de uma troca o saldo engana; só conta quando ninguém captura em seguida.
    final following = i + 1 < ucis.length ? parseUci(pos, ucis[i + 1]) : null;
    final pending = following == null
        ? legalMoves(pos).any((m) => exchangeGain(pos, m) > 0)
        : isCapture(pos, following);
    if (!pending && !pos.isCheck) gain = material(pos, side) - start;
  }
  return gain;
}

/// Peças que o lance ataca de uma vez: o rei, peças mais valiosas ou sem defesa.
List<Map<String, String>> forkTargets(Position pos, NormalMove move) {
  final next = pos.playUnchecked(move);
  final attacker = next.board.pieceAt(move.to)!;
  final victim = next.turn;
  final reached = attacks(attacker, move.to, next.board.occupied);
  final targets = <Map<String, String>>[];
  for (final square in reached.intersect(next.board.bySide(victim)).squares) {
    final role = next.board.roleAt(square)!;
    if (role == Role.pawn) continue;
    final worthMore = (values[role] ?? 0) > (values[attacker.role] ?? 100);
    final loose = next.board.attacksTo(square, victim).isEmpty;
    if (role == Role.king || worthMore || loose) {
      targets.add({'piece': roleName(role), 'square': square.name});
    }
  }
  return targets;
}

/// O lance avança um peão que protegia o rei já rocado ou recolhido numa ala?
bool weakensKing(Position pos, NormalMove move) {
  if (pos.board.roleAt(move.from) != Role.pawn) return false;
  final king = pos.board.kingOf(pos.turn);
  if (king == null || king.file == File.d || king.file == File.e) return false;
  final white = pos.turn == Side.white;
  return king.rank == (white ? Rank.first : Rank.eighth) &&
      move.from.rank == (white ? Rank.second : Rank.seventh) &&
      (king.file - move.from.file).abs() <= 1;
}
