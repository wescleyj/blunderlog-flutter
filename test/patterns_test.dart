import 'package:blunderlog/core/patterns.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/data.dart';

void main() {
  test('sem partidas não há perguntas', () => expect(patterns(const []), isEmpty));

  test('com pouco histórico, diz que ainda é cedo em vez de concluir', () {
    final found = {
      for (final q in patterns([played(1, true)])) q.key: q,
    };
    expect(found['progress']!.answer, contains('cedo'));
    expect(found['pieces']!.trainKind, isEmpty);
  });

  test('com bastante histórico, aponta a fase e o que treinar', () {
    final games = [for (var n = 0; n < 40; n++) played(n, true)];
    final found = {for (final q in patterns(games)) q.key: q};
    expect(found['phases']!.items, hasLength(1));
    expect(found['progress']!.answer, contains('estável'));
    expect(found['conversion']!.answer, contains('40 de 40'));
    expect(patterns(games, color: 'black'), isEmpty);
    expect(patterns(games, color: 'white').map((q) => q.key), isNot(contains('color')));
  });
}
