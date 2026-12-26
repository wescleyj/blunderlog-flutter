import 'dart:io';

import 'package:blunderlog/core/outfits.dart';
import 'package:blunderlog/core/streak.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  DateTime at(int day, [int hour = 12]) => DateTime(2026, 3, day, hour);

  Future<Streak> trained(Iterable<int> days) async {
    final streak = Streak();
    for (final d in days) {
      await streak.add(at(d));
    }
    return streak;
  }

  test('uma revisão por dia mantém a sequência, qualquer que seja a meta', () async {
    final streak = await trained([1, 2]);
    await streak.setGoal(20);
    expect(streak.count(at(3)), 2);
    await streak.add(at(3));
    expect(streak.count(at(3)), 3);
    expect(streak.count(at(5)), 0);
    expect(streak.record, 3);
  });

  test('o humor piora com a hora; 1 salva e a meta deixa radiante', () async {
    final streak = await trained([1]);
    expect(streak.at(at(2, 9)).mood, Mood.waiting);
    expect(streak.at(at(2, 14)).mood, Mood.impatient);
    expect(streak.at(at(2, 20)).mood, Mood.annoyed);
    expect(streak.at(at(2, 23)).mood, Mood.furious);
    expect(streak.at(at(2, 23)).title, 'Salve sua sequência!');
    await streak.add(at(2));
    expect(streak.at(at(2, 23)).mood, Mood.content);
    expect(streak.at(at(2, 23)).title, 'Sequência salva. Faltam 2.');
    await streak.add(at(2));
    await streak.add(at(2));
    expect(streak.at(at(2)).mood, Mood.radiant);
    await streak.setGoal(5);
    expect(streak.at(at(2)).mood, Mood.content);
  });

  test('o mesmo erro visto na partida vale uma vez por dia', () async {
    final streak = Streak();
    await streak.seeError('a', at(1));
    await streak.seeError('a', at(1));
    await streak.seeError('b', at(1));
    expect(streak.done(at(1)), 2);
    await streak.seeError('a', at(2));
    expect(streak.done(at(2)), 1);
  });

  test('a pergunta do foco vai para o widget, menos quando desligada', () async {
    final streak = await trained([1]);
    streak.setQuestion('Meu rei está ajudando?');
    expect(streak.timeline(at(1)).first['question'], 'Meu rei está ajudando?');
    expect(
      streak.timeline(at(2, 23)).firstWhere((e) => e['mood'] == 'furious')['question'],
      '',
    );
    await streak.setFocus(false);
    expect(streak.timeline(at(1)).first['question'], '');
  });

  test('sem sequência o rei nunca se irrita; caído, só no dia seguinte à falta', () async {
    expect(Streak().at(at(1, 23)).mood, Mood.waiting);
    final streak = await trained([1]);
    expect(streak.at(at(3, 23)).mood, Mood.fallen);
    expect(streak.at(at(4)).mood, Mood.waiting);
    expect(streak.at(at(4)).title, 'Vamos começar de novo?');
  });

  test('Páscoa e Carnaval de qualquer ano', () {
    expect(easter(2025), DateTime(2025, 4, 20));
    expect(easter(2027), DateTime(2027, 3, 28));
    expect(easter(2038), DateTime(2038, 4, 25));
    expect(outfitAt(DateTime(2027, 2, 9, 15), 0), 'carnival'); // terça
    expect(outfitAt(DateTime(2027, 2, 10, 15), 0), 'summer'); // quarta de cinzas
    expect(outfitAt(DateTime(2027, 3, 26, 15), 0), 'easter');
  });

  test('quando duas roupas coincidem, vence a mais rara', () {
    expect(outfitAt(DateTime(2027, 10, 12, 8), 40), 'children');
    expect(outfitAt(DateTime(2027, 12, 10, 8), 40), 'santa');
    expect(outfitAt(DateTime(2027, 12, 31, 8), 40), 'newyear');
    expect(outfitAt(DateTime(2027, 3, 10, 8), 40), 'scarf');
    expect(outfitAt(DateTime(2027, 3, 12, 3), 29), 'night');
    expect(outfitAt(DateTime(2027, 3, 12, 8), 0), 'morning');
  });

  test('madrugada e manhã nunca têm rei irritado', () async {
    final streak = await trained([1]);
    final moods = {
      for (final e in streak.timeline(at(1, 0)))
        if (e['outfit'] == 'night' || e['outfit'] == 'morning') e['mood'],
    };
    expect(moods.difference({'radiant', 'content', 'waiting', 'fallen'}), isEmpty);
    expect(moods, contains('fallen'));
  });

  test('há roupa em todos os meses, em qualquer ano', () {
    for (var year = 2026; year < 2040; year++) {
      for (var month = 1; month <= 12; month++) {
        final worn = {
          for (var d = 1; d <= 28; d++) outfitAt(DateTime(year, month, d, 15), 0, seed: 7),
        }..removeAll(['', 'secret']);
        expect(worn, isNotEmpty, reason: '$month/$year');
      }
    }
    expect(fathersDay(2026), 9);
    expect(fathersDay(2027), 8);
  });

  test('um dia secreto por ano e visitas raras, no máximo uma por dia', () {
    var secret = 0;
    final visits = <String>{};
    for (var i = 0; i < 365; i++) {
      final day = DateTime(2027, 1, 1 + i);
      if (outfitAt(DateTime(day.year, day.month, day.day, 15), 0, seed: 99) == 'secret') secret++;
      final names = {
        for (var h = 0; h < 24; h++) surpriseAt(DateTime(day.year, day.month, day.day, h), 99),
      }..remove('');
      expect(names.length, lessThanOrEqualTo(1));
      if (names.isNotEmpty) visits.add('$i');
      expect(surpriseAt(DateTime(day.year, day.month, day.day, 23), 99), '');
    }
    expect(secret, 1);
    expect(visits.length, inInclusiveRange(3, 25));
  });

  test('grava e lê de volta', () async {
    final folder = await Directory.systemTemp.createTemp();
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}/s.json');
    final streak = Streak(file);
    await streak.seeError('a', at(1));
    await streak.setGoal(10);
    await streak.markInvited();
    final again = Streak(file);
    await again.load();
    await again.seeError('a', at(1));
    expect(again.done(at(1)), 1);
    expect(again.goal, 10);
    expect(again.goalChosen, isTrue);
    expect(again.invited, isTrue);
  });
}
