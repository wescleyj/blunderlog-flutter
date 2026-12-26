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

const milestone = 30; // dias seguidos para ganhar o cachecol

/// Nome da roupa, ou vazio. Quando duas coincidem, vence a mais rara: data comemorativa,
/// depois dezembro, depois o marco da sequência e por último a hora do dia.
String outfitAt(DateTime t, int streak) {
  final day = DateTime.utc(t.year, t.month, t.day);
  final e = easter(t.year);
  // Em UTC, a diferença em dias não sofre com horário de verão.
  final fromEaster = day.difference(DateTime.utc(e.year, e.month, e.day)).inDays;
  final special = switch ((t.month, t.day)) {
    (12, 31) || (1, 1) => 'newyear',
    (5, 1) => 'labor',
    (6, >= 20 && <= 24) => 'junina',
    (7, 20) => 'chess',
    (8, 11) => 'student',
    (10, 12) => 'children',
    _ => '',
  };
  if (special.isNotEmpty) return special;
  if (fromEaster >= -50 && fromEaster <= -47) return 'carnival'; // sábado a terça
  if (fromEaster >= -2 && fromEaster <= 0) return 'easter'; // sexta a domingo
  if (t.month == 12) return 'santa';
  if (streak >= milestone) return 'scarf';
  if (t.hour < 6) return 'night';
  if (t.hour < 12) return 'morning';
  return '';
}
