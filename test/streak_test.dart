import 'dart:io';

import 'package:blunderlog/core/outfits.dart';
import 'package:blunderlog/core/streak.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  DateTime at(int day, [int hour = 12]) => DateTime(2026, 3, day, hour);

  Future<Streak> trained(Iterable<int> days) async {
    final streak = Streak();
    for (final d in days) {
      for (var i = 0; i < dailyGoal; i++) {
        await streak.add(at(d));
      }
    }
    return streak;
  }

  test('a meta são três revisões e a sequência conta até ontem', () async {
    final streak = await trained([1, 2]);
    expect(streak.count(at(3)), 2);
    await streak.add(at(3));
    await streak.add(at(3));
    expect(streak.count(at(3)), 2);
    await streak.add(at(3));
    expect(streak.count(at(3)), 3);
    expect(streak.count(at(5)), 0);
    expect(streak.record, 3);
  });

  test('o humor piora com a hora e melhora com o treino', () async {
    final streak = await trained([1]);
    expect(streak.at(at(2, 9)).mood, Mood.waiting);
    expect(streak.at(at(2, 14)).mood, Mood.impatient);
    expect(streak.at(at(2, 20)).mood, Mood.annoyed);
    expect(streak.at(at(2, 23)).mood, Mood.furious);
    expect(streak.at(at(2, 23)).title, 'Salve sua sequência!');
    await streak.add(at(2));
    expect(streak.at(at(2, 23)).mood, Mood.annoyed);
    await streak.completeGame(at(2));
    expect(streak.at(at(2, 23)).mood, Mood.content);
    for (var i = dailyGoal; i < radiantGoal; i++) {
      await streak.add(at(2));
    }
    expect(streak.at(at(2)).mood, Mood.radiant);
  });

  test('sem sequência o rei nunca se irrita; caído, só no dia seguinte à falta', () async {
    expect(Streak().at(at(1, 23)).mood, Mood.waiting);
    final streak = await trained([1]);
    expect(streak.at(at(3, 23)).mood, Mood.fallen);
    expect(streak.at(at(4)).mood, Mood.waiting);
    expect(streak.at(at(4)).title, 'Vamos começar de novo?');
  });

  test('a linha do tempo cobre os próximos dias sem o app', () async {
    final streak = await trained([1]);
    final line = streak.timeline(at(1, 10));
    expect(
      [for (final e in line) e['mood']].take(13),
      [
        'content', 'content', 'content', 'content', 'content', // hoje, das 10h em diante
        'waiting', 'waiting', 'waiting', 'impatient', 'annoyed', 'furious', // amanhã
        'fallen', 'fallen', // depois de amanhã
      ],
    );
    final furious = line.firstWhere((e) => e['mood'] == 'furious');
    expect(furious['deadline'], DateTime(2026, 3, 3).millisecondsSinceEpoch);
  });

  test('Páscoa e Carnaval de qualquer ano', () {
    expect(easter(2025), DateTime(2025, 4, 20));
    expect(easter(2027), DateTime(2027, 3, 28));
    expect(easter(2038), DateTime(2038, 4, 25));
    expect(outfitAt(DateTime(2027, 2, 9, 15), 0), 'carnival'); // terça
    expect(outfitAt(DateTime(2027, 2, 10, 15), 0), '');
    expect(outfitAt(DateTime(2027, 3, 26, 15), 0), 'easter');
  });

  test('quando duas roupas coincidem, vence a mais rara', () {
    expect(outfitAt(DateTime(2027, 10, 12, 8), 40), 'children');
    expect(outfitAt(DateTime(2027, 12, 10, 8), 40), 'santa');
    expect(outfitAt(DateTime(2027, 12, 31, 8), 40), 'newyear');
    expect(outfitAt(DateTime(2027, 3, 10, 8), 40), 'scarf');
    expect(outfitAt(DateTime(2027, 3, 10, 3), 29), 'night');
    expect(outfitAt(DateTime(2027, 3, 10, 8), 0), 'morning');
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

  test('grava e lê de volta', () async {
    final folder = await Directory.systemTemp.createTemp();
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}/s.json');
    final streak = Streak(file);
    await streak.completeGame(at(1));
    await streak.markInvited();
    final again = Streak(file);
    await again.load();
    expect(again.done(at(1)), dailyGoal);
    expect(again.invited, isTrue);
  });
}
