/// Flashcards: as posições em que você mais erra, com revisão espaçada (FSRS, o mesmo do
/// Anki) e a conferência do lance pelo Stockfish. O mesmo que training.py na versão web.
library;

import 'package:dartchess/dartchess.dart' hide Move;
import 'package:fsrs/fsrs.dart' as fsrs;

import 'analyzer.dart';
import 'board.dart';
import 'classify.dart' as classify;
import 'engine.dart';
import 'insights.dart';
import 'models.dart';

const sessionSize = 10;

/// Agenda de uma posição, como é gravada no aparelho.
class Schedule {
  Schedule(this.card, {this.lastCorrect = false});
  final fsrs.Card card;
  final bool lastCorrect;

  Map<String, dynamic> toJson() => {'card': card.toMap(), 'lastCorrect': lastCorrect};
  factory Schedule.fromJson(Map<String, dynamic> j) => Schedule(
    fsrs.Card.fromMap(Map<String, dynamic>.from(j['card'])),
    lastCorrect: j['lastCorrect'] == true,
  );
}

Schedule reschedule(Schedule? old, bool correct, DateTime now) {
  final card = old?.card ?? fsrs.Card(cardId: now.millisecondsSinceEpoch, due: now);
  final result = fsrs.Scheduler().reviewCard(
    card,
    correct ? fsrs.Rating.good : fsrs.Rating.again,
    reviewDateTime: now,
  );
  return Schedule(result.card, lastCorrect: correct);
}

class Session {
  Session(this.total, this.cards, this.nextDue);
  final int total; // posições com erro, vencidas ou não
  final List<Repeated> cards;
  final DateTime? nextDue;
}

/// Recaídas primeiro, depois as vencidas e as novas, das posições que mais pesam hoje.
Session buildSession(
  Insights insights,
  Map<String, Schedule> schedule,
  DateTime now, {
  String color = '',
  String kind = '',
  String phase = '',
}) {
  var rows = insights.groups(color: color, phase: phase);
  if (kind.isNotEmpty) {
    final wanted = {for (final item in insights.errors(kind: kind)) item.move.position};
    rows = rows.where((r) => wanted.contains(r.example.move.position)).toList();
  }
  final urgent = <Repeated>[], due = <Repeated>[], fresh = <Repeated>[];
  DateTime? next;
  for (final row in rows) {
    if (row.example.move.bestLine.isEmpty) continue;
    final known = schedule[row.example.move.position];
    // A recaída não espera a agenda, a não ser que você já a tenha acertado depois dela.
    final reviewed =
        known != null &&
        known.lastCorrect &&
        (known.card.lastReview?.isAfter(row.lastSeen) ?? false);
    if (row.state.relapse && !reviewed) {
      urgent.add(row);
    } else if (known == null) {
      fresh.add(row);
    } else if (!known.card.due.isAfter(now)) {
      due.add(row);
    } else if (next == null || known.card.due.isBefore(next)) {
      next = known.card.due;
    }
  }
  return Session(rows.length, [...urgent, ...due, ...fresh].take(sessionSize).toList(), next);
}

/// Resultado de um lance tentado num flashcard.
class Answer {
  Answer(
    this.correct,
    this.isBest,
    this.attempt,
    this.why, {
    this.comparison = '',
    this.equal = false,
  });
  final bool correct, isBest;

  /// Num lance bom que não é o primeiro do motor: a comparação em uma linha.
  final String comparison;
  final bool equal; // tão bom quanto o primeiro do motor

  /// O lance tentado, analisado como um erro (só quando está errado).
  final Move? attempt;

  /// Por que o lance tentado perde ou, se está certo, por que funciona.
  final String why;
}

/// Diferença de chance de vitória que não separa um lance do outro.
const _sameChance = 2;

/// Por que um lance bom funciona, só com o que dá para ver no tabuleiro e na resposta do
/// motor a ele.
String praise(Position pos, NormalMove move, List<String> reply, double chance) {
  final after = pos.playUnchecked(move);
  final chanceText = 'Sua chance de vitória fica em ${chance.round()}%.';
  if (after.isCheckmate) return 'Dá xeque-mate.';
  final role = pos.board.roleAt(move.from)!;
  final home = move.from.rank.value == (pos.turn == Side.white ? 0 : 7);
  final reasons = <String>[
    if (classify.exchangeGain(pos, move) > 0)
      'Ganha material: captura ${noun(roleName(pos.board.roleAt(move.to) ?? Role.pawn), 'o')} '
          'em ${move.to.name}.',
    if (isCastling(pos, move)) 'Põe o seu rei em segurança e liga as torres.',
    if (after.isCheck) 'Dá xeque.',
    if (role != Role.king && classify.threatened(pos, move.from))
      'Tira ${noun(roleName(role), 'seu')} do ataque.',
    if (classify.forkTargets(pos, move).length >= 2) 'Ataca duas peças de uma vez.',
    if (home && classify.phase(pos) == 'opening' && (role == Role.knight || role == Role.bishop))
      'Coloca ${noun(roleName(role), 'o')} no jogo.',
    if (role == Role.pawn && const {'d4', 'e4', 'd5', 'e5'}.contains(move.to.name))
      'Ocupa o centro.',
  ];
  final safe = reply.isNotEmpty && classify.lineGain(after, reply, pos.turn) >= 0;
  return [
    ...reasons.take(2),
    if (safe) 'Na melhor resposta do adversário você não perde material.',
    chanceText,
  ].join(' ');
}

/// [uci] nulo quer dizer "não sei".
Future<Answer> judge(Move move, String? uci, Future<Evaluation> Function(Position) evaluate) async {
  if (uci == null) return Answer(false, false, null, '');
  final pos = fromFen(move.fen);
  final best = move.bestLine.first;
  if (uci == best) {
    final why = praise(pos, parseUci(pos, best)!, move.bestLine.skip(1).toList(), move.winBefore);
    return Answer(true, true, null, why);
  }
  final attempt = parseUci(pos, uci);
  if (attempt == null) throw ArgumentError('lance ilegal');
  final after = pos.playUnchecked(attempt);
  final reply = await evaluate(after);
  final winAfter = reply.winFor(pos.turn);
  // Quase não perde nada em relação ao que havia: também está certo.
  final lost = move.winBefore - winAfter;
  if (lost < classify.inaccuracy) {
    final first = parseUci(pos, best)!;
    final equal = lost <= _sameChance;
    final gain = classify.exchangeGain(pos, first) > 0
        ? ' Ele ganha ${noun(roleName(pos.board.roleAt(first.to) ?? Role.pawn), 'o')}.'
        : '';
    return Answer(
      true,
      false,
      null,
      praise(pos, attempt, reply.line, winAfter),
      equal: equal,
      comparison: equal
          ? 'Ele e ${describe(pos, first)} são igualmente bons.'
          : 'Um pouco melhor seria ${describe(pos, first)}: ${move.winBefore.round()}% contra '
                '${winAfter.round()}% do seu.$gain',
    );
  }
  final found = classify.kind(
    pos,
    attempt,
    best: move.bestLine,
    reply: reply.line,
    mateBefore: move.mateBefore,
    mateAfter: reply.mateFor(pos.turn),
    gamePhase: classify.phase(pos),
  );
  final wrong = Move(
    ply: move.ply,
    fen: move.fen,
    uci: uci,
    phase: move.phase,
    winBefore: move.winBefore,
    winAfter: winAfter,
    loss: move.winBefore - winAfter,
    severity: 'mistake',
    kind: found.name,
    detail: found.detail,
    bestLine: move.bestLine,
    replyLine: reply.line.take(classify.rawPlies).toList(),
  );
  final story = {for (final s in steps(wrong)) s.key: s.text};
  final played = story['played']!;
  // A primeira frase só repete o lance, que a tela já mostra.
  final why = [played.substring(played.indexOf('. ') + 2), ?story['punished']].join(' ');
  return Answer(false, false, wrong, why);
}

/// Nós para conferir um lance: o mesmo da segunda olhada da análise.
final answerNodes = quickEffort.$2;
