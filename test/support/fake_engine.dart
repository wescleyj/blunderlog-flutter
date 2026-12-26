import 'dart:async';

import 'package:blunderlog/core/engine.dart';
import 'package:dartchess/dartchess.dart';

/// Um motor de mentira, instantâneo, para testar as telas sem o Stockfish.
class FakeChannel implements UciChannel {
  final _lines = StreamController<String>.broadcast();
  String _fen = kInitialFEN;

  static Future<Engine> start() async {
    final engine = Engine(FakeChannel());
    await engine.start();
    return engine;
  }

  void _say(String line) => scheduleMicrotask(() {
    if (!_lines.isClosed) _lines.add(line);
  });

  @override
  void send(String line) {
    if (line == 'uci') _say('uciok');
    if (line == 'isready') _say('readyok');
    if (line.startsWith('position fen ')) _fen = line.substring(13);
    if (line.startsWith('go ')) {
      final pos = Chess.fromSetup(Setup.parseFen(_fen));
      final from = pos.legalMoves.entries.firstWhere((e) => e.value.isNotEmpty);
      final move = NormalMove(from: from.key, to: from.value.squares.first).uci;
      _say('info depth 1 score cp 0 pv $move');
      _say('bestmove $move');
    }
  }

  @override
  Stream<String> get lines => _lines.stream;
  @override
  Future<void> close() => _lines.close();
}
