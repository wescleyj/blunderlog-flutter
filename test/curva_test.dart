import 'package:blunderlog/core/models.dart';
import 'package:blunderlog/core/swings.dart';
import 'package:blunderlog/ui/game_chart.dart';
import 'package:blunderlog/ui/theme.dart';
import 'package:chessground/chessground.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/data.dart';

Move at(int ply, double before, double after, {String severity = '', String phase = 'opening'}) =>
    Move(
      ply: ply,
      fen: 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
      uci: 'e2e4',
      phase: phase,
      winBefore: before,
      winAfter: after,
      loss: before - after,
      severity: severity,
      kind: severity.isEmpty ? '' : 'missed_capture',
      detail: const {'piece': 'rook', 'square': 'd5'},
    );

Game game(List<Move> moves) {
  final base = played(1, false);
  return Game(
    id: base.id,
    url: '',
    pgn: samplePgn,
    color: 'white',
    result: 'loss',
    opponent: 'rival',
    timeClass: 'blitz',
    baseSeconds: 180,
    increment: 2,
    opening: '',
    playedAt: base.playedAt,
    status: GameStatus.done,
    moves: moves,
  );
}

void main() {
  test('viradas: erro seu, erro do oponente e se você aproveitou', () {
    final timeline = Timeline.of(
      game([
        at(0, 50, 50),
        at(2, 80, 40, severity: 'blunder'), // o oponente errou antes e você devolveu
        at(4, 40, 40, phase: 'middlegame'),
        at(6, 70, 70, phase: 'endgame'), // errou de novo e você aproveitou
      ]),
    )!;
    expect(timeline.swings.map((s) => (s.ply, s.mine, s.used)), [
      (1, false, false),
      (2, true, false),
      (5, false, true),
    ]);
    expect(timeline.phases, {'middlegame': 4, 'endgame': 6});
    expect(timeline.chance, [50, 50, 80, 40, 40, 40, 70, 70]);
  });

  test('todos os seus erros aparecem, mesmo passando de cinco', () {
    final timeline = Timeline.of(
      game([for (var i = 0; i < 8; i++) at(i * 2, 80, 20.0 + i, severity: 'blunder')]),
    )!;
    expect(timeline.swings.where((s) => s.mine).length, 8);
    expect(timeline.swings.every((s) => s.mine), isTrue);
  });

  test('erros do oponente, mesmo maiores, só ocupam o que sobrar', () {
    final timeline = Timeline.of(
      game([
        // O oponente erra feio antes de cada lance seu; você erra pouco nos quatro primeiros.
        for (var i = 0; i < 8; i++)
          at(i * 2, 90, i < 4 ? 75 : 10, severity: i < 4 ? 'mistake' : ''),
      ]),
    )!;
    expect(timeline.swings.where((s) => s.mine).length, 4);
    expect(timeline.swings.length, maxSwings);
  });

  test('sem lances não há curva', () => expect(Timeline.of(game([])), isNull));

  testWidgets('abre na sua pior virada e o toque muda o tabuleiro', (tester) async {
    tester.view.physicalSize = const Size(720, 1520);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final data = game([at(0, 50, 50), at(2, 80, 40, severity: 'blunder'), at(4, 70, 70)]);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme(),
        home: Scaffold(body: ListView(children: [GameChart(data, Timeline.of(data)!)])),
      ),
    );
    expect(find.text('Seu lance'), findsOneWidget); // passo a passo do seu erro
    final curve = find.byKey(const Key('curva'));
    final box = tester.getRect(curve);
    // O losango do erro do oponente, no lance 1 (ponto 2 de 0 a 5).
    await tester.tapAt(Offset(box.left + box.width * 2 / 5, box.center.dy));
    await tester.pump();
    expect(find.text('Erro do oponente: você deixou passar'), findsOneWidget);
    await tester.drag(curve, const Offset(1000, 0));
    await tester.pump();
    expect(find.byType(StaticChessboard), findsOneWidget);
    await tester.tapAt(Offset(box.left, box.center.dy));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
