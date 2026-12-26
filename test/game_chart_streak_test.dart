import 'package:blunderlog/core/swings.dart';
import 'package:blunderlog/ui/game_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/data.dart';

void main() {
  testWidgets('ver os erros só conta depois de um toque, e uma vez', (tester) async {
    final game = played(1, true);
    final timeline = Timeline.of(game)!;
    var seen = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [GameChart(game, timeline, onErrorsSeen: () => seen++)],
          ),
        ),
      ),
    );
    expect(seen, 0);
    final curve = tester.getRect(find.byKey(const Key('curva')));
    for (var i = 0; i <= 20; i++) {
      await tester.tapAt(Offset(curve.left + 1 + (curve.width - 2) * i / 20, curve.center.dy));
      await tester.pump();
    }
    expect(seen, 1);
  });
}
