/// Os dados guardados no aparelho: uma partida e os lances do jogador nela.
library;

import 'diagnose.dart';
import 'openings.dart';

const lichessPrefix = 'lichess:';

enum GameStatus { pending, done, skipped, failed }

class Game {
  Game({
    required this.id,
    required this.url,
    required this.pgn,
    required this.color,
    required this.result,
    required this.opponent,
    required this.timeClass,
    required this.baseSeconds,
    required this.increment,
    required this.opening,
    required this.playedAt,
    this.status = GameStatus.pending,
    this.deep = false,
    this.ignored = false,
    List<Move>? moves,
  }) : moves = moves ?? [];

  final String id;
  final String url;
  final String pgn;
  final String color; // white | black
  final String result; // win | loss | draw
  final String opponent;
  final String timeClass;
  final int? baseSeconds;
  final int increment;
  final String opening;
  final DateTime playedAt;
  GameStatus status;

  /// Já passou pela segunda análise, mais funda (só as partidas mais recentes).
  bool deep;

  /// A pessoa mandou desconsiderar: fica na lista, fora das lições e dos cartões.
  bool ignored;
  List<Move> moves;

  /// O identificador do Lichess leva prefixo; o resto é do Chess.com.
  bool get fromLichess => id.startsWith(lichessPrefix);
  String get site => fromLichess ? 'Lichess' : 'Chess.com';

  int count(String severity) => moves.where((m) => m.severity == severity).length;

  Map<String, dynamic> toJson() => {
    'id': id,
    'url': url,
    'pgn': pgn,
    'color': color,
    'result': result,
    'opponent': opponent,
    'timeClass': timeClass,
    'baseSeconds': baseSeconds,
    'increment': increment,
    'opening': opening,
    'playedAt': playedAt.toIso8601String(),
    'status': status.name,
    'deep': deep,
    'ignored': ignored,
    'moves': [for (final m in moves) m.toJson()],
  };

  factory Game.fromJson(Map<String, dynamic> j) => Game(
    id: j['id'],
    url: j['url'],
    pgn: j['pgn'],
    color: j['color'],
    result: j['result'],
    opponent: j['opponent'],
    timeClass: j['timeClass'],
    baseSeconds: j['baseSeconds'],
    increment: j['increment'],
    // Partidas guardadas por versões antigas ganham o nome certo sem analisar de novo.
    opening: openingFor(j['opening'], j['pgn']),
    playedAt: DateTime.parse(j['playedAt']),
    status: GameStatus.values.byName(j['status']),
    // Até a regra 3 a linha do melhor lance podia vir cortada, e o rótulo saía errado.
    // Nas partidas recentes, a análise funda refaz.
    deep: j['deep'] == true && !(j['moves'] as List).any(_cutShort),
    ignored: j['ignored'] == true,
    moves: [for (final m in j['moves']) Move.fromJson(m)],
  );

  static bool _cutShort(Object? m) =>
      m is Map &&
      ((m['rules'] as int?) ?? 0) < 4 &&
      (m['severity'] == 'mistake' || m['severity'] == 'blunder') &&
      m['mateBefore'] == null &&
      ((m['bestLine'] as List?)?.length ?? 0) < 3;
}

/// Um lance do jogador, avaliado pelo Stockfish. Lances do adversário não entram.
class Move {
  Move({
    required this.ply,
    required this.fen,
    required this.uci,
    required this.phase,
    required this.winBefore,
    required this.winAfter,
    required this.loss,
    this.clockBefore,
    this.secondsSpent,
    this.severity = '',
    this.kind = '',
    this.detail = const {},
    this.bestLine = const [],
    this.replyLine = const [],
    this.mateBefore,
    this.mateAfter,
    this.shallowLoss,
  });

  /// Um lance a partir do dado bruto, classificado pelas regras atuais.
  factory Move.diagnosed(int ply, Raw raw, double? clockBefore, double? secondsSpent) {
    final found = diagnose(raw);
    return Move(
      ply: ply,
      fen: raw.fen,
      uci: raw.uci,
      phase: raw.phase,
      winBefore: raw.winBefore,
      winAfter: raw.winAfter,
      loss: raw.loss,
      clockBefore: clockBefore,
      secondsSpent: secondsSpent,
      severity: found.severity,
      kind: found.kind,
      detail: found.detail,
      bestLine: raw.bestLine,
      replyLine: raw.replyLine,
      mateBefore: raw.mateBefore,
      mateAfter: raw.mateAfter,
      shallowLoss: raw.shallowLoss,
    );
  }

  final int ply;
  final String fen; // antes do lance
  final String uci;
  final String phase; // opening | middlegame | endgame
  final double winBefore, winAfter, loss;
  final double? clockBefore, secondsSpent;
  final String severity; // '' | inaccuracy | mistake | blunder
  final String kind;
  final Map<String, dynamic> detail;
  final List<String> bestLine, replyLine;

  /// Dado bruto do motor, do ponto de vista de quem jogou.
  final int? mateBefore, mateAfter;
  final double? shallowLoss;

  /// Imprecisão não entra em lição.
  bool get isError => severity == 'mistake' || severity == 'blunder';

  /// FEN sem os contadores: a mesma posição em partidas diferentes tem a mesma chave.
  String get position => fen.split(' ').take(4).join(' ');
  int get moveNumber => ply ~/ 2 + 1;

  Map<String, dynamic> toJson() => {
    'ply': ply,
    'fen': fen,
    'uci': uci,
    'phase': phase,
    'winBefore': winBefore,
    'winAfter': winAfter,
    'loss': loss,
    if (clockBefore != null) 'clockBefore': clockBefore,
    if (secondsSpent != null) 'secondsSpent': secondsSpent,
    'rules': rulesVersion,
    if (mateBefore != null) 'mateBefore': mateBefore,
    if (mateAfter != null) 'mateAfter': mateAfter,
    if (shallowLoss != null) 'shallowLoss': shallowLoss,
    if (bestLine.isNotEmpty) 'bestLine': bestLine,
    if (replyLine.isNotEmpty) 'replyLine': replyLine,
    if (severity.isNotEmpty) ...{'severity': severity, 'kind': kind, 'detail': detail},
  };

  factory Move.fromJson(Map<String, dynamic> j) {
    final stored = Move(
      ply: j['ply'],
      fen: j['fen'],
      uci: j['uci'],
      phase: j['phase'],
      winBefore: (j['winBefore'] as num).toDouble(),
      winAfter: (j['winAfter'] as num).toDouble(),
      loss: (j['loss'] as num).toDouble(),
      clockBefore: (j['clockBefore'] as num?)?.toDouble(),
      secondsSpent: (j['secondsSpent'] as num?)?.toDouble(),
      severity: j['severity'] ?? '',
      kind: j['kind'] ?? '',
      detail: Map<String, dynamic>.from(j['detail'] ?? {}),
      bestLine: List<String>.from(j['bestLine'] ?? []),
      replyLine: List<String>.from(j['replyLine'] ?? []),
      mateBefore: j['mateBefore'],
      mateAfter: j['mateAfter'],
      shallowLoss: (j['shallowLoss'] as num?)?.toDouble(),
    );
    return j['rules'] == rulesVersion ? stored : stored._upgraded(j['rules'] == null);
  }

  /// Reclassifica um lance salvo. As versões antigas não guardavam mate nem a busca rasa:
  /// os dois saem do que foi decidido na época.
  Move _upgraded(bool legacy) {
    final mateIn = detail['mate_in'] as int?;
    final wasShallow = legacy && severity == 'inaccuracy' && loss >= teachFloor;
    return Move.diagnosed(
      ply,
      (
        fen: fen,
        uci: uci,
        phase: phase,
        winBefore: winBefore,
        winAfter: winAfter,
        loss: loss,
        mateBefore: mateBefore ?? (legacy && kind == 'missed_mate' ? mateIn : null),
        mateAfter: mateAfter ?? (legacy && kind == 'allowed_mate' ? -mateIn! : null),
        shallowLoss: shallowLoss ?? (wasShallow ? 0 : null),
        bestLine: bestLine,
        replyLine: replyLine,
      ),
      clockBefore,
      secondsSpent,
    );
  }
}
