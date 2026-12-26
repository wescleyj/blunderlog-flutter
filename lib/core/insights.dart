/// O que se repete e o quanto ainda importa: o mesmo que relevance.py, insights.py,
/// recent.py, explain.py e a parte de posições repetidas de training.py.
library;

import 'dart:math';

import 'board.dart';
import 'lessons.dart';
import 'models.dart';

const overcomeStreak = 3, learnedStreak = 2, relapseBoost = 2;
const halfLifeGames = 40;

/// Um tipo de erro perde metade do peso a cada [cleanHalfLife] partidas sem ele, e sai da
/// lista depois de [cleanToOvercome].
const cleanHalfLife = 5, cleanToOvercome = 10;

/// Sem causa visível no tabuleiro: aparece na partida, mas não é ponto fraco.
const vagueKinds = {'positional'};

double recency(int age) => pow(0.5, age / halfLifeGames).toDouble();

class PositionState {
  const PositionState(this.cleanStreak, this.score, this.relapse);
  final int cleanStreak; // partidas seguidas, depois do último erro, em que você acertou
  final double score;
  final bool relapse; // voltou a errar o que já tinha aprendido
  bool get overcome => cleanStreak >= overcomeStreak;
}

/// Um erro e a partida em que aconteceu.
typedef Mistake = ({Game game, Move move});

/// Tudo o que as telas perguntam, calculado sobre as partidas já analisadas.
class Insights {
  Insights(Iterable<Game> all, {this.recentGames = 30})
    : games = all.where((g) => g.status == GameStatus.done).toList()
        ..sort((a, b) => b.playedAt.compareTo(a.playedAt)) {
    states = _positions();
  }

  /// Da mais recente para a mais antiga.
  final List<Game> games;

  /// O "agora" das contagens: as mesmas partidas recentes que a pessoa mandou analisar.
  final int recentGames;
  late final Map<String, PositionState> states;
  late final Map<Game, int> _ages = {for (var i = 0; i < games.length; i++) games[i]: i};

  Map<String, PositionState> _positions() {
    final wrong = {
      for (final g in games)
        for (final m in g.moves)
          if (m.isError) m.position,
    };
    // Por posição e partida, em ordem de data: errou nela alguma vez nessa partida?
    final history = <String, Map<Game, bool>>{};
    for (final game in games.reversed) {
      for (final move in game.moves) {
        if (!wrong.contains(move.position)) continue;
        final seen = history.putIfAbsent(move.position, () => {});
        seen[game] = (seen[game] ?? false) || move.isError;
      }
    }
    final ages = {for (var i = 0; i < games.length; i++) games[i]: i};
    return history.map((position, seen) {
      var streak = 0;
      var relapse = false;
      var weight = 0.0;
      for (final entry in seen.entries) {
        if (!entry.value) {
          streak++;
          continue;
        }
        // Vale até você acertar de novo: um segundo erro seguido continua sendo recaída.
        relapse = relapse || streak >= learnedStreak;
        streak = 0;
        weight += recency(ages[entry.key]!);
      }
      relapse = relapse && streak == 0;
      final score = weight * pow(0.5, streak) * (relapse ? relapseBoost : 1);
      return MapEntry(position, PositionState(streak, score.toDouble(), relapse));
    });
  }

  Iterable<Mistake> errors({String color = '', String kind = '', String phase = ''}) sync* {
    for (final game in games) {
      if (color.isNotEmpty && game.color != color) continue;
      for (final move in game.moves) {
        if (move.isError &&
            (kind.isEmpty || move.kind == kind) &&
            (phase.isEmpty || move.phase == phase)) {
          yield (game: game, move: move);
        }
      }
    }
  }

  /// Tipos de erro, do que mais importa hoje ao que menos importa.
  List<KindRank> ranking({String color = '', String phase = ''}) {
    final order = <Game, int>{};
    for (final game in games) {
      if (color.isEmpty || game.color == color) order[game] = order.length;
    }
    final totals = <String, KindRank>{};
    final seen = <String, Set<int>>{}; // em que partidas (0 é a mais recente) o tipo apareceu
    for (final (:game, :move) in errors(color: color, phase: phase)) {
      if (vagueKinds.contains(move.kind)) continue;
      final row = totals.putIfAbsent(move.kind, () => KindRank(move.kind));
      row.count++;
      seen.putIfAbsent(move.kind, () => {}).add(order[game]!);
      final state = states[move.position];
      // Acertos seguidos valem para a posição repetida: superada, ela deixa de pesar.
      if (state == null || !state.overcome) row.score += recency(_ages[game]!);
      if (state != null && state.relapse) row.relapse = true;
      if (order[game]! < recentGames) {
        row.recent++;
      } else if (order[game]! < 2 * recentGames) {
        row.previous++;
      }
    }
    for (final row in totals.values) {
      final ages = seen[row.kind]!.toList()..sort();
      final clean = ages.first;
      row.score *= pow(0.5, clean / cleanHalfLife);
      if (clean >= cleanToOvercome) row.score = 0;
      // Sumiu por partidas suficientes para contar como aprendido, e voltou.
      for (var i = 1; i < ages.length && ages[i - 1] < cleanToOvercome; i++) {
        if (ages[i] - ages[i - 1] > cleanToOvercome) row.relapse = true;
      }
      // A recaída dobra o peso uma vez só: chama atenção sem prender o topo da lista.
      if (row.relapse) row.score *= relapseBoost;
      if (order.length >= 2 * recentGames) {
        if (row.previous > 0 && row.recent <= row.previous * 0.75) {
          row.trend = 'down';
        } else if (row.recent > 0 && row.recent >= row.previous * 1.25) {
          row.trend = 'up';
        }
      }
    }
    final active = [
      for (final row in totals.values)
        if (row.score > 0) row,
    ];
    active.sort((a, b) {
      if (a.score != b.score) return b.score.compareTo(a.score);
      if (a.count != b.count) return b.count - a.count;
      return a.kind.compareTo(b.kind);
    });
    return active;
  }

  /// Posições em que o jogador já errou mais de uma vez: o puxão de orelha.
  List<Repeated> repeated({String color = '', String phase = '', bool overcome = false}) => groups(
    color: color,
    phase: phase,
    overcome: overcome,
  ).where((r) => r.errors >= 2).take(30).toList();

  /// Uma linha por posição com erro, das que mais importam hoje às que menos importam.
  List<Repeated> groups({String color = '', String phase = '', bool overcome = false}) {
    final groups = <String, List<Mistake>>{};
    for (final item in errors(color: color, phase: phase)) {
      groups.putIfAbsent(item.move.position, () => []).add(item);
    }
    final reached = <String, Set<Game>>{};
    for (final game in games) {
      if (color.isNotEmpty && game.color != color) continue;
      for (final move in game.moves) {
        if (groups.containsKey(move.position)) {
          reached.putIfAbsent(move.position, () => {}).add(game);
        }
      }
    }
    final rows = <Repeated>[];
    for (final entry in groups.entries) {
      final state = states[entry.key]!;
      if (state.overcome != overcome) continue;
      // O pior erro serve de exemplo; em empate, o mais recente (já vem primeiro).
      var worst = entry.value.first;
      for (final item in entry.value) {
        if (item.move.loss > worst.move.loss) worst = item;
      }
      // `games` está da mais recente para a mais antiga: o primeiro erro é o último visto.
      final seen = entry.value.first.game.playedAt;
      rows.add(Repeated(worst, reached[entry.key]!.length, entry.value.length, state, seen));
    }
    rows.sort((a, b) {
      if (a.state.score != b.state.score) {
        return b.state.score.compareTo(a.state.score);
      }
      if (a.errors != b.errors) return b.errors - a.errors;
      return b.example.move.loss.compareTo(a.example.move.loss);
    });
    return rows;
  }

  /// A única lição para levar de uma partida para a próxima.
  Takeaway? takeaway(Game game) {
    Move? worst;
    var worstRelapse = false;
    final errors = game.moves.where((m) => m.isError).toList();
    final concrete = errors.where((m) => !vagueKinds.contains(m.kind));
    for (final move in concrete.isEmpty ? errors : concrete) {
      final relapse = states[move.position]?.relapse ?? false;
      // Para a lição da partida, uma recaída vale mais que um erro maior e isolado.
      if (worst == null ||
          (relapse && !worstRelapse) ||
          (relapse == worstRelapse && move.loss > worst.loss)) {
        worst = move;
        worstRelapse = relapse;
      }
    }
    if (worst == null) return null;
    final kind = worst.kind;
    final before = games
        .where(
          (g) =>
              g.playedAt.isBefore(game.playedAt) && g.moves.any((m) => m.isError && m.kind == kind),
        )
        .length;
    return Takeaway(worst, lessons[kind]!, worstRelapse, before);
  }
}

class KindRank {
  KindRank(this.kind);
  final String kind;
  int count = 0, recent = 0, previous = 0;
  double score = 0;
  bool relapse = false;
  String trend = '';
}

class Repeated {
  Repeated(this.example, this.reached, this.errors, this.state, this.lastSeen);
  final DateTime lastSeen; // última vez que errou aqui
  final Mistake example;
  final int reached, errors;
  final PositionState state;
}

class Takeaway {
  Takeaway(this.move, this.lesson, this.relapse, this.timesBefore);
  final Move move;
  final Lesson lesson;
  final bool relapse;
  final int timesBefore;
}

/// Um passo da história de um erro, com o seu tabuleiro.
class Step {
  Step(this.key, this.fen, this.from, this.to, this.text, [this.line = '']);
  final String key; // before | played | punished | better
  final String fen;
  final String? from, to;
  final String text, line;
}

/// Nestes tipos nada é punido na hora: o erro foi deixar passar uma chance.
const _missed = {'missed_mate', 'missed_capture', 'missed_tactic', 'missed_pawn'};

List<Step> steps(Move move) {
  final pos = fromFen(move.fen);
  final played = parseUci(pos, move.uci)!;
  final after = pos.playUnchecked(played);
  final result = [
    Step('before', move.fen, null, null, _situation(move)),
    Step(
      'played',
      after.fen,
      played.from.name,
      landing(pos, played).name,
      'Você jogou ${describe(pos, played)}. ${_flaw(move)}',
    ),
  ];
  final reply = move.replyLine.isEmpty ? null : parseUci(after, move.replyLine.first);
  if (reply != null && !_missed.contains(move.kind)) {
    result.add(
      Step(
        'punished',
        after.playUnchecked(reply).fen,
        reply.from.name,
        landing(after, reply).name,
        'A melhor resposta é ${describe(after, reply)}. ${_punishment(move)}',
        linePt(after, move.replyLine),
      ),
    );
  }
  final best = move.bestLine.isEmpty ? null : parseUci(pos, move.bestLine.first);
  if (best != null) {
    result.add(
      Step(
        'better',
        pos.playUnchecked(best).fen,
        best.from.name,
        landing(pos, best).name,
        'O melhor era ${describe(pos, best)}. ${_reward(move)}',
        linePt(pos, move.bestLine),
      ),
    );
  }
  return result;
}

String _situation(Move move) {
  final side = move.fen.split(' ')[1] == 'w' ? 'brancas' : 'pretas';
  var text = 'É a sua vez, de $side. Sua chance de vitória é de ${move.winBefore.round()}%.';
  if (move.clockBefore != null) {
    text += ' Você tem ${seconds(move.clockBefore!)} no relógio';
    if (move.secondsSpent != null) {
      text += ' e vai gastar ${seconds(move.secondsSpent!)} neste lance';
    }
    text += '.';
  }
  return text;
}

String _flaw(Move move) {
  final drop =
      'Sua chance de vitória caiu de ${move.winBefore.round()}% para ${move.winAfter.round()}%.';
  final d = move.detail;
  switch (move.kind) {
    case 'hung_piece':
    case 'ignored_threat':
      final where = '${noun(d['piece'], 'seu')} em ${d['square']}';
      if (d['moved_there'] == true) {
        final end = noun(d['piece'], 'o').startsWith('a ') ? 'a' : 'o';
        return '${where[0].toUpperCase()}${where.substring(1)} pode ser capturad$end. $drop';
      }
      if (move.kind == 'ignored_threat') {
        return 'Mas $where já estava sob ataque. $drop';
      }
      return 'Com isso, $where fica sem defesa suficiente. $drop';
    case 'missed_capture':
      return 'Mas ${noun(d['piece'], 'o')} em ${d['square']} estava de graça. $drop';
    case 'lost_pawn':
      return 'Isso entrega um peão. $drop';
    case 'missed_pawn':
      return 'Mas o peão em ${d['square']} podia ser ganho. $drop';
    case 'missed_mate':
      return 'Mas havia mate em ${d['mate_in']}. $drop';
    default:
      return drop;
  }
}

String _punishment(Move move) {
  final d = move.detail;
  switch (move.kind) {
    case 'hung_piece':
    case 'ignored_threat':
      return 'Você perde ${noun(d['piece'], 'o')} sem compensação suficiente.';
    case 'allowed_fork':
      final targets = [
        for (final t in d['targets'] as List) '${noun(t['piece'], 'o')} em ${t['square']}',
      ];
      final last = targets.removeLast();
      return 'Ela ataca ao mesmo tempo ${targets.join(', ')} e $last.';
    case 'lost_pawn':
      return 'Você fica com um peão a menos.';
    case 'allowed_tactic':
      return 'É o começo de uma sequência que ganha material.';
    case 'allowed_mate':
      return 'A partir daqui o mate é forçado, em ${d['mate_in']}.';
    case 'king_safety':
      return 'Ele aproveita o espaço aberto perto do seu rei.';
    default:
      return 'Você não perde material na hora, mas a posição fica mais difícil.';
  }
}

String _reward(Move move) {
  switch (move.kind) {
    case 'missed_mate':
      return 'É o primeiro lance do mate forçado.';
    case 'missed_capture':
      return 'Ganha ${noun(move.detail['piece'], 'o')} com segurança.';
    case 'missed_tactic':
      return 'É o começo de uma sequência que ganha material.';
    case 'missed_pawn':
      return 'Ganha um peão com segurança.';
    default:
      return 'Ele mantém a sua chance de vitória em ${move.winBefore.round()}%.';
  }
}
