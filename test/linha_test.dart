import 'dart:async';

import 'package:blunderlog/core/analyzer.dart';
import 'package:blunderlog/core/board.dart';
import 'package:blunderlog/core/classify.dart';
import 'package:blunderlog/core/engine.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;

// Posição inventada a partir de um caso comum: a torre se oferece e um garfo recupera a dama.
const fen = '3rr1k1/1R3Np1/5n2/4p2p/2p5/q1P1P1P1/P3QK1P/5R2 b - - 0 25';

/// Responde sempre com a mesma linha.
class Fixed implements UciChannel {
  Fixed(this.pv);
  final String pv;
  final _lines = StreamController<String>.broadcast();
  int searches = 0;

  @override
  void send(String line) {
    final answer = switch (line.split(' ').first) {
      'uci' => 'uciok',
      'isready' => 'readyok',
      'go' => 'info depth 9 score cp 0 pv $pv\nbestmove x',
      _ => null,
    };
    if (line.startsWith('go ')) searches++;
    if (answer != null) {
      scheduleMicrotask(() => answer.split('\n').forEach(_lines.add));
    }
  }

  @override
  Stream<String> get lines => _lines.stream;
  @override
  Future<void> close() => _lines.close();
}

void main() {
  final pos = fromFen(fen);
  final quiet = parseUci(pos, 'd8a8')!;

  Kind of(List<String> best) => kind(pos, quiet, best: best, gamePhase: 'middlegame');

  test('a colheita depois de um xeque no meio ainda é tática perdida', () {
    final best = ['d8d2', 'f7h6', 'g8h7', 'e2d2', 'f6e4', 'f2g1', 'e4d2'];
    expect(of(best).name, 'missed_tactic');
  });

  test('linha cortada no primeiro lance é completada', () async {
    final channel = Fixed('e2d2 f6e4 f2g1 e4d2');
    final engine = Engine(channel);
    await engine.start();
    final found = await complete(engine, pos, const Evaluation(10, null, ['d8d2']), 1000);
    expect(found.line, ['d8d2', 'e2d2', 'f6e4', 'f2g1', 'e4d2']);
    expect(found.whiteWin, 10);
    expect(of(found.line).name, 'missed_tactic');
  });

  test('linha inteira ou de mate não pede outra busca', () async {
    final channel = Fixed('a1a2');
    final engine = Engine(channel);
    await engine.start();
    const whole = Evaluation(10, null, ['d8d2', 'e2d2', 'f6e4', 'f2g1', 'e4d2']);
    const mate = Evaluation(0, -1, ['d8d2']);
    expect(await complete(engine, pos, whole, 1000), same(whole));
    expect(await complete(engine, pos, mate, 1000), same(mate));
    expect(channel.searches, 0);
  });
}
