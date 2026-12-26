/// Sequência de dias de treino e o humor do rei. O widget não calcula nada: recebe daqui a
/// linha do tempo pronta (o que mostrar e a partir de quando).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'outfits.dart';

const dailyGoal = 3; // revisões que mantêm a sequência
const radiantGoal = 10;

enum Mood { radiant, content, waiting, impatient, annoyed, furious, fallen }

/// Horas em que o humor de quem ainda não treinou muda.
const moodHours = [14, 20, 23];

/// Fim da madrugada e da manhã: só a roupa muda.
const outfitHours = [6, 12];

/// Até onde o widget sabe o que mostrar sem o app ser aberto.
const timelineDays = 60;

/// O que o widget e o app mostram num instante.
class KingState {
  const KingState(this.mood, this.streak, this.done, this.title);
  final Mood mood;
  final int streak, done;
  final String title;

  String get subtitle => done >= dailyGoal
      ? days
      : streak > 0
      ? '$days, $done de $dailyGoal hoje'
      : '$done de $dailyGoal hoje';

  String get days => streak == 1 ? '1 dia seguido' : '$streak dias seguidos';
}

String dayKey(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

// Pelo calendário, e não "menos 24 horas": o horário de verão não muda o dia.
DateTime _day(DateTime d, [int delta = 0]) => DateTime(d.year, d.month, d.day + delta);

class Streak extends ChangeNotifier {
  Streak([this.file]);
  final File? file;

  /// Revisões por dia (chave `aaaa-mm-dd`, no horário do celular).
  final Map<String, int> days = {};

  /// Já mostramos o convite do widget.
  bool invited = false;

  Future<void> load() async {
    try {
      final json = jsonDecode(await file!.readAsString()) as Map<String, dynamic>;
      (json['days'] as Map).forEach((k, v) {
        if (v is int) days['$k'] = v;
      });
      invited = json['invited'] == true;
    } catch (_) {
      // Ainda não treinou nada.
    }
    notifyListeners();
  }

  Future<void> _writing = Future.value();

  /// Uma gravação de cada vez: duas juntas disputariam o mesmo arquivo temporário.
  Future<void> _save() {
    final f = file;
    if (f == null) return Future.value();
    final text = jsonEncode({'days': days, 'invited': invited});
    final done = _writing.then((_) async {
      final temporary = File('${f.path}.novo');
      await temporary.writeAsString(text, flush: true);
      await temporary.rename(f.path);
    });
    _writing = done.catchError((Object _) {});
    return done;
  }

  /// Uma posição respondida, certa ou errada.
  Future<void> add([DateTime? now]) => _set(now ?? DateTime.now(), (n) => n + 1);

  /// Ver todos os erros de uma partida cumpre a meta do dia.
  Future<void> completeGame([DateTime? now]) =>
      _set(now ?? DateTime.now(), (n) => n < dailyGoal ? dailyGoal : n);

  Future<void> _set(DateTime now, int Function(int) change) async {
    final key = dayKey(now);
    final before = days[key] ?? 0, after = change(before);
    if (after == before) return;
    days[key] = after;
    notifyListeners();
    await _save();
  }

  Future<void> markInvited() async {
    invited = true;
    await _save();
  }

  int done(DateTime now) => days[dayKey(now)] ?? 0;
  bool _met(DateTime day) => done(day) >= dailyGoal;

  /// Dias seguidos com a meta, contando hoje se já foi cumprida.
  int count(DateTime now) {
    var day = _met(now) ? _day(now) : _day(now, -1);
    var n = 0;
    while (_met(day)) {
      n++;
      day = _day(day, -1);
    }
    return n;
  }

  int get record {
    var best = 0;
    for (final key in days.keys) {
      final day = DateTime.parse(key);
      if (!_met(day) || _met(_day(day, -1))) continue; // só o começo de cada sequência
      var n = 0;
      while (_met(_day(day, n))) {
        n++;
      }
      if (n > best) best = n;
    }
    return best;
  }

  KingState at(DateTime now, {int? best}) {
    final n = done(now), streak = count(now);
    KingState state(Mood mood, String title) => KingState(mood, streak, n, title);
    if (n >= radiantGoal) return state(Mood.radiant, 'Que treino! Estou nas nuvens.');
    if (n >= dailyGoal) return state(Mood.content, 'Meta de hoje feita.');
    final missing = dailyGoal - n;
    final waiting = n > 0
        ? 'Faltam $missing para a meta.'
        : 'Bora revisar $dailyGoal posições?';
    if (streak == 0) {
      // Só o dia seguinte ao que faltou mostra o rei caído.
      final lost = !_met(_day(now, -1)) && _met(_day(now, -2));
      if (lost && n == 0) return state(Mood.fallen, 'Caí. Uma revisão e eu levanto.');
      return state(Mood.waiting, n == 0 && (best ?? record) > 0 ? 'Vamos começar de novo?' : waiting);
    }
    var step = moodHours.where((h) => now.hour >= h).length;
    if (n > 0 && step > 0) step--; // já começou: um degrau mais calmo
    return switch (step) {
      0 => state(Mood.waiting, waiting),
      1 => state(Mood.impatient, 'Ainda estou esperando…'),
      2 => state(Mood.annoyed, 'O dia está acabando, hein.'),
      _ => state(Mood.furious, streak == 1 ? 'Salve sua sequência!' : 'Salve seus $streak dias!'),
    };
  }

  /// O que o widget mostra de agora em diante, se ninguém abrir o app.
  List<Map<String, Object>> timeline(DateTime now) {
    final times = [
      now,
      for (var d = 0; d < timelineDays; d++)
        for (final hour in [0, ...outfitHours, ...moodHours])
          DateTime(now.year, now.month, now.day + d, hour),
    ].where((t) => !t.isBefore(now)).toList()..sort();
    final best = record;
    return [for (final t in times) _entry(t, at(t, best: best))];
  }

  Map<String, Object> _entry(DateTime t, KingState state) => {
    'from': t.millisecondsSinceEpoch,
    'mood': state.mood.name,
    'outfit': outfitAt(t, state.streak),
    'title': state.title,
    'subtitle': state.subtitle,
    'streak': state.streak,
    'done': state.done,
    // Só na última hora há contagem até a meia-noite.
    'deadline': state.mood == Mood.furious ? _day(t, 1).millisecondsSinceEpoch : 0,
  };
}
