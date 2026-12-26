import 'dart:async';

import 'package:blunderlog/core/analyzer.dart';
import 'package:blunderlog/core/classify.dart' as classify;
import 'package:blunderlog/core/board.dart';
import 'package:blunderlog/core/engine.dart';
import 'package:dartchess/dartchess.dart' show Chess;
import 'package:flutter_test/flutter_test.dart' hide Evaluation;

/// Responde toda busca com as mesmas linhas.
class Says implements UciChannel {
  Says(this.info);
  final List<String> info;
  final _lines = StreamController<String>.broadcast();

  @override
  void send(String line) => scheduleMicrotask(() {
    if (line == 'uci') _lines.add('uciok');
    if (line == 'isready') _lines.add('readyok');
    if (line.startsWith('go')) {
      info.forEach(_lines.add);
      _lines.add('bestmove 0000');
    }
  });

  @override
  Stream<String> get lines => _lines.stream;
  @override
  Future<void> close() async {}
}

Future<Engine> engineSaying(List<String> info) async {
  final engine = Engine(Says(info));
  await engine.start();
  return engine;
}

void main() {
  test('placar parcial não corta a linha do motor', () async {
    final engine = await engineSaying([
      'info depth 9 score cp 40 pv e2e4 e7e5 g1f3 b8c6',
      'info depth 10 score cp 55 lowerbound pv e2e4',
    ]);
    final found = await engine.evaluate(Chess.initial, 1);
    expect(found.line, ['e2e4', 'e7e5', 'g1f3', 'b8c6']);
    expect(found.whiteWin, winChance(55));
  });

  test('outro primeiro lance no placar parcial vale: a linha antiga não é dele', () async {
    final engine = await engineSaying([
      'info depth 9 score cp 40 pv e2e4 e7e5',
      'info depth 10 score cp 55 lowerbound pv d2d4',
    ]);
    expect((await engine.evaluate(Chess.initial, 1)).line, ['d2d4']);
  });

  test('havendo mate curto, só ensina lance que também dá mate', () async {
    final engine = await engineSaying([
      'info depth 9 multipv 1 score mate 2 pv g1f3',
      'info depth 9 multipv 2 score cp 1500 pv e2e4',
    ]);
    final best = (await engine.candidates(Chess.initial, 1, 2)).first;
    final taught = await recommend(
      engine,
      Chess.initial,
      best,
      1,
      'a2a3',
      human: (_) async => {'e2e4': 0.9, 'g1f3': 0.1},
    );
    expect(taught.line.first, 'g1f3');
  });

  test('lance longe do topo da mesma busca não passa por bom', () async {
    final engine = await engineSaying([
      'info depth 9 multipv 1 score cp 200 pv g1f3',
      'info depth 9 multipv 2 score cp 20 pv e2e4',
    ]);
    final taught = await recommend(
      engine,
      Chess.initial,
      Evaluation(winChance(40)),
      1,
      'a2a3',
      human: (_) async => {'e2e4': 0.9},
    );
    expect(taught.line.first, 'g1f3');
  });

  test('quem capturou a torre não "deixou de capturar" um bispo', () {
    final pos = fromFen('r3k3/8/8/2b5/8/8/8/Q1Q1K3 w - - 0 30');
    final found = classify.kind(
      pos,
      parseUci(pos, 'a1a8')!,
      best: ['c1c5'],
      gamePhase: 'endgame',
    );
    expect(found.name, isNot('missed_capture'));
  });
}
