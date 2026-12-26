/// Os dados guardados no aparelho: uma partida e os lances do jogador nela.
library;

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
  List<Move> moves;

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
    opening: j['opening'],
    playedAt: DateTime.parse(j['playedAt']),
    status: GameStatus.values.byName(j['status']),
    deep: j['deep'],
    moves: [for (final m in j['moves']) Move.fromJson(m)],
  );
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
  });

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
    if (severity.isNotEmpty) ...{
      'severity': severity,
      'kind': kind,
      'detail': detail,
      'bestLine': bestLine,
      'replyLine': replyLine,
    },
  };

  factory Move.fromJson(Map<String, dynamic> j) => Move(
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
  );
}
