/// Classifica um lance ruim: gravidade, fase da partida e tipo de erro.
///
/// O tipo sai de regras simples sobre a linha do
/// Stockfish, na ordem do que ensina mais: mate, peça pendurada, tática sofrida, tática
/// perdida e, sem ganho material, o tipo de posição.
library;

import 'dart:math';

import 'package:dartchess/dartchess.dart';

import 'board.dart';
import 'engine.dart' show material;

// Pontos de chance de vitória: a mesma régua do Lichess (0,1, 0,2 e 0,3 na escala de -1 a 1).
const inaccuracy = 5.0, mistake = 10.0, blunder = 15.0;
const stillWinning = 85.0; // acima disso, a queda não vira lição
const materialGain = 2; // ao menos uma peça menor ou a qualidade
const delayedGain = 4; // ganho que vale olhar mais longe: a dama por uma torre
const mateHorizon = 5;
const linePlies = 5; // até três lances seus: o que dá para calcular na partida
const rawPlies = 8; // guardados para classificar: uma dama presa só cai depois de várias trocas
const earlyQueen = 8; // até este lance, sair com a dama sem capturar é sair cedo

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

/// [mateBefore] e [mateAfter] são de quem jogou: positivo dá mate, negativo leva.
Kind kind(
  Position pos,
  NormalMove played, {
  List<String> best = const [],
  List<String> reply = const [],
  int? mateBefore,
  int? mateAfter,
  required String gamePhase,
}) {
  final me = pos.turn;
  final next = pos.playUnchecked(played);

  final mateAgainst = next.isGameOver || mateAfter == null ? null : -mateAfter;
  if (mateAgainst != null &&
      mateAgainst > 0 &&
      mateAgainst <= mateHorizon &&
      !(mateBefore != null && mateBefore < 0)) {
    return _kind('allowed_mate', {'mate_in': mateAgainst});
  }
  if (mateBefore != null &&
      mateBefore > 0 &&
      mateBefore <= mateHorizon &&
      !(mateAfter != null && mateAfter > 0)) {
    return _kind('missed_mate', {'mate_in': mateBefore});
  }

  final captured = capturedValue(pos, played);
  final answer = reply.isEmpty ? null : parseUci(next, reply.first);
  if (answer != null) {
    if (captured - exchangeGain(next, answer) <= -materialGain) {
      final square = answer.to;
      final moved = square == played.to;
      return _kind(!moved && threatened(pos, square) ? 'ignored_threat' : 'hung_piece', {
        'piece': roleName(next.board.roleAt(square) ?? Role.pawn),
        'square': square.name,
        'moved_there': moved,
      });
    }
    if (captured + lineGain(next, reply, me, rawPlies) <= -materialGain) {
      final targets = forkTargets(next, answer);
      return targets.length >= 2
          ? _kind('allowed_fork', {'targets': targets})
          : _kind('allowed_tactic');
    }
    // A linha do motor pode parar no xeque duplo, antes de a peça cair.
    final royal = _royalFork(next, answer);
    if (royal != null) return _kind('allowed_fork', {'targets': royal});
  }

  final better = best.isEmpty ? null : parseUci(pos, best.first);
  if (better != null) {
    // Se o seu lance capturou tanto quanto, a falta não foi de captura.
    if (exchangeGain(pos, better) >= materialGain &&
        exchangeGain(pos, better) > exchangeGain(pos, played)) {
      return _kind('missed_capture', {
        'piece': roleName(pos.board.roleAt(better.to) ?? Role.pawn),
        'square': better.to.name,
      });
    }
    // Um xeque no meio da troca empurra a colheita para além de três lances seus.
    if (lineGain(pos, best, me) >= materialGain ||
        lineGain(pos, best, me, rawPlies) >= delayedGain) {
      return _kind('missed_tactic');
    }
  }

  // Um peão a menos: a resposta leva um peão seu e a linha não o devolve.
  if (answer != null &&
      isCapture(next, answer) &&
      capturedValue(next, answer) == values[Role.pawn] &&
      captured + lineGain(next, reply, me, rawPlies) == -values[Role.pawn]!) {
    return _kind('lost_pawn', {'square': answer.to.name});
  }
  if (better != null && exchangeGain(pos, better) > 0) {
    return _kind('missed_pawn', {'square': better.to.name});
  }

  if (weakensKing(pos, played) || _checks(next, reply) >= 2) {
    return _kind('king_safety');
  }
  if (gamePhase == 'endgame' && _quietEndgame(pos, better)) {
    return _kind('endgame_technique');
  }
  if (gamePhase == 'opening' && _breaksPrinciple(pos, played)) {
    return _kind('opening_principles');
  }
  // Sem causa que se veja no tabuleiro: conta como erro, mas não vira ponto fraco.
  return _kind('positional');
}

/// A peça em [square] já podia ser ganha antes do lance?
/// A peça em [square] pode ser capturada com lucro se o adversário jogar agora.
bool threatened(Position pos, Square square) {
  final Position passed;
  try {
    passed = fromFen(_passFen(pos));
  } on PositionSetupException {
    return false; // em xeque não dá para "passar a vez"
  }
  return legalMoves(passed).any((m) => m.to == square && exchangeGain(passed, m) >= materialGain);
}

String _passFen(Position pos) {
  final parts = pos.fen.split(' ');
  parts[1] = parts[1] == 'w' ? 'b' : 'w';
  parts[3] = '-';
  return parts.join(' ');
}

/// Xeque que também ataca uma peça que vale mais do que quem ataca, ou está sem defesa.
List<Map<String, String>>? _royalFork(Position next, NormalMove reply) {
  if (!next.playUnchecked(reply).isCheck || exchangeGain(next, reply) > 0) {
    return null;
  }
  final targets = forkTargets(next, reply);
  final king = targets.any((t) => t['piece'] == 'king');
  return king && targets.length >= 2 ? targets : null;
}

/// Quantos xeques o adversário dá na linha dele.
int _checks(Position pos, List<String> line) {
  var checks = 0;
  for (var i = 0; i < line.length && i < linePlies; i++) {
    final move = parseUci(pos, line[i]);
    if (move == null) break;
    pos = pos.playUnchecked(move);
    if (i.isEven && pos.isCheck) checks++;
  }
  return checks;
}

/// Final sem damas em que o certo era andar com o rei ou um peão.
bool _quietEndgame(Position pos, NormalMove? best) {
  if (pos.board.queens.isNotEmpty || best == null) return false;
  final role = pos.board.roleAt(best.from);
  return role == Role.king || role == Role.pawn;
}

/// Dama cedo sem capturar, ou a mesma peça menor de novo com outra ainda em casa.
bool _breaksPrinciple(Position pos, NormalMove move) {
  if (isCapture(pos, move)) return false;
  final role = pos.board.roleAt(move.from);
  if (role == Role.queen) return pos.fullmoves <= earlyQueen;
  if (role != Role.knight && role != Role.bishop) return false;
  final home = pos.turn == Side.white ? Rank.first : Rank.eighth;
  final waiting = pos.board
      .bySide(pos.turn)
      .intersect(pos.board.knights.union(pos.board.bishops))
      .squares
      .any((s) => s.rank == home);
  return move.from.rank != home && waiting;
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
int lineGain(Position pos, List<String> line, Side side, [int plies = linePlies]) {
  final start = material(pos, side);
  var gain = 0;
  final ucis = line.take(plies).toList();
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
