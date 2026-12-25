/// Partidas inventadas para os testes.
library;

import 'package:blunderlog/core/models.dart';

final start = DateTime.utc(2026, 11, 10, 12);

const samplePgn = '''[Event "Live Chess"]
[Site "Chess.com"]
[White "Aluno"]
[Black "rival"]
[Result "0-1"]

1. e4 {[%clk 0:03:00]} 1... e5 {[%clk 0:02:59]} 2. Nf3 {[%clk 0:02:58]}
2... Nc6 {[%clk 0:02:57]} 3. Bc4 {[%clk 0:02:50]} 3... Nd4 {[%clk 0:02:55]}
4. Nxe5 {[%clk 0:02:40]} 4... Qg5 {[%clk 0:02:50]} 5. Nxf7 {[%clk 0:02:30]}
5... Qxg2 {[%clk 0:02:45]} 6. Rf1 {[%clk 0:02:00]} 6... Qxe4+ {[%clk 0:02:40]}
7. Be2 {[%clk 0:01:40]} 7... Nf3# {[%clk 0:02:35]} 0-1
''';

Map<String, dynamic> rawGame([Map<String, dynamic> changes = const {}]) => {
  'url': 'https://www.chess.com/game/live/1',
  'uuid': 'uuid-1',
  'rules': 'chess',
  'time_class': 'blitz',
  'time_control': '180+2',
  'end_time': start.millisecondsSinceEpoch ~/ 1000,
  'eco': 'https://www.chess.com/openings/Italian-Game-Giuoco-Piano-4.c3',
  'white': {'username': 'Aluno', 'rating': 900, 'result': 'resigned'},
  'black': {'username': 'rival', 'rating': 950, 'result': 'win'},
  'pgn': samplePgn,
  ...changes,
};

/// Uma partida que passa por uma posição com uma torre de graça; `n` maior é mais recente.
Game played(int n, bool erred) => Game(
  id: 'g$n',
  url: '',
  pgn: samplePgn,
  color: 'white',
  result: 'loss',
  opponent: 'rival',
  timeClass: 'blitz',
  baseSeconds: 180,
  increment: 2,
  opening: 'Abertura Italiana',
  playedAt: start.add(Duration(hours: n)),
  status: GameStatus.done,
  deep: true,
  moves: [
    Move(
      ply: 0,
      fen: '4k3/8/8/3r4/8/8/3Q4/4K3 w - - 0 1',
      uci: erred ? 'e1f1' : 'd2d5',
      phase: 'middlegame',
      winBefore: 80,
      winAfter: erred ? 50 : 80,
      loss: erred ? 30 : 0,
      severity: erred ? 'blunder' : '',
      kind: erred ? 'missed_capture' : '',
      detail: erred ? {'piece': 'rook', 'square': 'd5'} : const {},
      bestLine: erred ? const ['d2d5'] : const [],
    ),
  ],
);
