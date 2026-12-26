/// Que roupa o rei veste em cada momento. Tudo calculado no aparelho, para qualquer ano.
library;

/// Domingo de Páscoa (algoritmo de Meeus para o calendário gregoriano).
DateTime easter(int year) {
  final a = year % 19, b = year ~/ 100, c = year % 100;
  final h = (19 * a + b - b ~/ 4 - (b - (b + 8) ~/ 25 + 1) ~/ 3 + 15) % 30;
  final l = (32 + 2 * (b % 4) + 2 * (c ~/ 4) - h - c % 4) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final n = h + l - 7 * m + 114;
  return DateTime(year, n ~/ 31, n % 31 + 1);
}

/// Segundo domingo de agosto.
int fathersDay(int year) => 8 + (DateTime.sunday - DateTime(year, 8).weekday) % 7;

const milestone = 30; // dias seguidos para ganhar o cachecol

// Em UTC, a diferença em dias não sofre com horário de verão.
int _daysSince(DateTime t, DateTime start) => DateTime.utc(
  t.year,
  t.month,
  t.day,
).difference(DateTime.utc(start.year, start.month, start.day)).inDays;

// Sorteio que dá o mesmo resultado sempre que se pergunta pelo mesmo dia.
int _mix(int a, int b) {
  var x = (a * 0x45d9f3b + b + 0x2545f) & 0x3fffffff;
  for (var i = 0; i < 3; i++) {
    x = (((x >> 13) ^ x) * 0x45d9f3b) & 0x3fffffff;
  }
  return (x >> 16) ^ (x & 0xffff);
}

/// Nome da roupa, ou vazio. Quando duas coincidem, vence a mais rara: data de um dia, festa
/// móvel, temporada, dezembro, o marco da sequência e por último a hora do dia.
String outfitAt(DateTime t, int streak, {int seed = 0}) {
  // Um dia por ano, diferente em cada aparelho.
  if (_daysSince(t, DateTime(t.year)) == _mix(seed, t.year) % 365) return 'secret';
  final fromEaster = _daysSince(t, easter(t.year));
  final day = switch ((t.month, t.day)) {
    (12, 31) || (1, 1) => 'newyear',
    (3, 8) => 'flower',
    (4, 23) => 'book',
    (5, 1) => 'labor',
    (7, 20) => 'chess',
    (8, 11) => 'student',
    (10, 12) => 'children',
    (11, 22) => 'music',
    _ => t.month == 8 && t.day == fathersDay(t.year) ? 'tie' : '',
  };
  if (day.isNotEmpty) return day;
  if (fromEaster >= -50 && fromEaster <= -47) return 'carnival'; // sábado a terça
  if (fromEaster >= -2 && fromEaster <= 0) return 'easter'; // sexta a domingo
  final season = switch ((t.month, t.day)) {
    (1, >= 10) || (2, <= 10) => 'summer',
    (6, >= 13) => 'junina',
    (7, <= 19) => 'winter',
    (9, >= 22) => 'spring',
    (10, >= 25) => 'halloween',
    (12, _) => 'santa',
    _ => '',
  };
  if (season.isNotEmpty) return season;
  if (streak >= milestone) return 'scarf';
  if (t.hour < 6) return 'night';
  if (t.hour < 12) return 'morning';
  return '';
}

/// Visitas raras ao lado do rei: no máximo uma por dia, num pedaço sorteado dele.
String surpriseAt(DateTime t, int seed) {
  final day = _mix(seed + 1, t.year * 400 + _daysSince(t, DateTime(t.year)));
  final name = switch (day % 365) {
    < 4 => 'queen',
    < 7 => 'knight',
    < 10 => 'pawn',
    _ => '',
  };
  if (name.isEmpty) return '';
  final slot = const [(6, 12), (12, 14), (14, 20), (20, 23)][(day ~/ 365) % 4];
  return t.hour >= slot.$1 && t.hour < slot.$2 ? name : '';
}
