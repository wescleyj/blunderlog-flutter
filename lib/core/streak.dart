/// Sequência de dias de treino e o humor do rei. O widget não calcula nada: recebe daqui a
/// linha do tempo pronta (o que mostrar e a partir de quando).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'l10n.dart';
import 'outfits.dart';

/// Metas que a pessoa pode escolher. Para manter a sequência basta um erro revisto no dia.
const goalOptions = [3, 5, 10, 15, 20];

enum Mood { radiant, content, waiting, impatient, annoyed, furious, fallen }

/// Horas em que o humor de quem ainda não treinou muda.
const moodHours = [14, 20, 23];

/// Fim da madrugada e da manhã: só a roupa muda.
const outfitHours = [6, 12];

/// Até onde o widget sabe o que mostrar sem o app ser aberto.
const timelineDays = 60;

/// O que o widget e o app mostram num instante.
class KingState {
  const KingState(this.mood, this.streak, this.done, this.goal, this.title);
  final Mood mood;
  final int streak, done, goal;
  final String title;

  String get subtitle => done >= goal
      ? days
      : streak > 0
      ? '$days, $today'
      : today;

  String get today => tr('$done de $goal hoje', '$done of $goal today');

  String get days => streak == 1
      ? tr('1 dia seguido', '1 day in a row')
      : tr('$streak dias seguidos', '$streak days in a row');
}

String dayKey(DateTime d) =>
    '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

// Pelo calendário, e não "menos 24 horas": o horário de verão não muda o dia.
DateTime _day(DateTime d, [int delta = 0]) => DateTime(d.year, d.month, d.day + delta);

class Streak extends ChangeNotifier {
  Streak([this.file]);
  final File? file;

  /// Meta do dia e se a pessoa já a escolheu.
  int goal = goalOptions.first;
  bool goalChosen = false;

  /// Mostrar no widget a pergunta do ponto fraco, e qual é ela agora.
  bool focus = true;
  String question = '';

  /// Erros já vistos hoje nas partidas: rever o mesmo não conta de novo.
  String _seenDay = '';
  final Set<String> _seen = {};

  /// Sorteia as datas secretas de cada aparelho.
  int seed = 0;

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
      if (goalOptions.contains(json['goal'])) goal = json['goal'] as int;
      goalChosen = json['goalChosen'] == true;
      focus = json['focus'] != false;
      _seenDay = json['seenDay'] is String ? json['seenDay'] as String : '';
      if (json['seen'] is List) _seen.addAll((json['seen'] as List).whereType<String>());
      if (json['seed'] is int) seed = json['seed'] as int;
    } catch (_) {
      // Ainda não treinou nada.
    }
    if (seed == 0) {
      seed = 1 + Random().nextInt(1 << 30);
      await _save();
    }
    notifyListeners();
  }

  Future<void> _writing = Future.value();

  /// Uma gravação de cada vez: duas juntas disputariam o mesmo arquivo temporário.
  Future<void> _save() {
    final f = file;
    if (f == null) return Future.value();
    final text = jsonEncode({
      'days': days,
      'seed': seed,
      'invited': invited,
      'goal': goal,
      'goalChosen': goalChosen,
      'focus': focus,
      'seenDay': _seenDay,
      'seen': [..._seen],
    });
    final done = _writing.then((_) async {
      final temporary = File('${f.path}.novo');
      await temporary.writeAsString(text, flush: true);
      await temporary.rename(f.path);
    });
    _writing = done.catchError((Object _) {});
    return done;
  }

  /// Um flashcard respondido, certo ou errado.
  Future<void> add([DateTime? now]) {
    final key = dayKey(now ?? DateTime.now());
    days[key] = (days[key] ?? 0) + 1;
    notifyListeners();
    return _save();
  }

  /// Um erro seu aberto numa partida; o mesmo erro vale uma vez por dia.
  Future<void> seeError(String position, [DateTime? now]) async {
    final key = dayKey(now ?? DateTime.now());
    if (_seenDay != key) {
      _seenDay = key;
      _seen.clear();
    }
    if (!_seen.add(position)) return;
    await add(now);
  }

  /// Vale de hoje em diante: os dias passados não mudam, porque basta 1 para mantê-los.
  Future<void> setGoal(int value) {
    goal = value;
    goalChosen = true;
    notifyListeners();
    return _save();
  }

  Future<void> setFocus(bool on) {
    focus = on;
    notifyListeners();
    return _save();
  }

  void setQuestion(String value) {
    if (value == question) return;
    question = value;
    notifyListeners();
  }

  Future<void> markInvited() async {
    invited = true;
    await _save();
  }

  int done(DateTime now) => days[dayKey(now)] ?? 0;
  bool _met(DateTime day) => done(day) >= 1;

  /// Dias seguidos com revisão, contando hoje se já houve.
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
    KingState state(Mood mood, String title) => KingState(mood, streak, n, goal, title);
    if (n >= goal) return state(Mood.radiant, tr('Meta do dia concluída!', 'Daily goal done!'));
    if (n > 0) {
      final missing = goal - n;
      return state(
        Mood.content,
        tr(
          'Sequência salva. ${missing == 1 ? 'Falta 1' : 'Faltam $missing'}.',
          'Streak saved. $missing to go.',
        ),
      );
    }
    if (streak == 0) {
      // Só o dia seguinte ao que faltou mostra o rei caído.
      if (!_met(_day(now, -1)) && _met(_day(now, -2))) {
        return state(
          Mood.fallen,
          tr('Caí. Uma revisão e eu levanto.', "I fell. One review and I'm up."),
        );
      }
      return state(
        Mood.waiting,
        (best ?? record) > 0
            ? tr('Vamos começar de novo?', 'Shall we start again?')
            : tr('Bora revisar hoje?', 'Review today?'),
      );
    }
    return switch (moodHours.where((h) => now.hour >= h).length) {
      0 => state(Mood.waiting, tr('Bora revisar hoje?', 'Review today?')),
      1 => state(Mood.impatient, tr('Ainda estou esperando…', 'Still waiting…')),
      2 => state(Mood.annoyed, tr('O dia está acabando, hein.', 'The day is running out.')),
      _ => state(
        Mood.furious,
        streak == 1
            ? tr('Salve sua sequência!', 'Save your streak!')
            : tr('Salve seus $streak dias!', 'Save your $streak days!'),
      ),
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
    'outfit': outfitAt(t, state.streak, seed: seed),
    'surprise': surpriseAt(t, seed),
    'title': state.title,
    'subtitle': state.subtitle,
    // O widget estreito não monta texto: recebe pronto, no idioma do app.
    'smallTitle': state.streak == 1
        ? tr('1 dia', '1 day')
        : tr('${state.streak} dias', '${state.streak} days'),
    'smallSubtitle': state.done >= state.goal ? tr('meta feita', 'goal done') : state.today,
    'streak': state.streak,
    'done': state.done,
    'goal': state.goal,
    // Na última hora a contagem ocupa o lugar da pergunta.
    'question': focus && state.mood != Mood.furious ? question : '',
    // Só na última hora há contagem até a meia-noite.
    'deadline': state.mood == Mood.furious ? _day(t, 1).millisecondsSinceEpoch : 0,
  };
}
