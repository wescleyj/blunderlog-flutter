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

  test('as respostas olham só as recentes; a evolução usa o histórico todo', () {
    // 40 antigas com erro e 30 recentes sem.
    final games = [for (var n = 0; n < 70; n++) played(n, n < 40)];
    Map<String, Question> by(int? recent) => {
      for (final q in patterns(games, recent: recent)) q.key: q,
    };
    final all = by(null), last = by(30);
    expect(all['conversion']!.answer, contains('70 de 70'));
    expect(last['conversion']!.answer, contains('30 de 30'));
    expect(all['phases']!.items.single.value, greaterThan(0));
    expect(last['phases']!.items.single.value, 0);
    expect(last['progress']!.answer, all['progress']!.answer);
    expect(last['progress']!.answer, contains('melhorando'));
  });
}
