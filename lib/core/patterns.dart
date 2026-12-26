/// Padrões: perguntas sobre como você joga, respondidas com os lances analisados.
library;

import 'board.dart';
import 'l10n.dart';
import 'lessons.dart';
import 'models.dart';
import 'openings.dart';

const _minOpeningGames = 3, _minMoves = 30, _minTrendGames = 10, _minCount = 5;
const _clearRatio = 1.25, _trendRatio = 0.10;
const _winning = 80;
String get _howRate => tr(
  'Erros a cada 100 lances seus. Conta como erro o lance que derruba sua chance de vitória '
      'em 10 pontos ou mais.',
  'Errors per 100 of your moves. A move counts as an error when it drops your winning chance by '
      '10 points or more.',
);

class Bar {
  Bar(this.label, this.note, this.value, [this.key = '']);
  final String label, note, key;
  final double value;
}

/// O que a resposta pede da pessoa: atenção, nada, ou mais partidas.
enum Verdict { problem, ok, unknown }

/// A resposta resumida para o bloco da tela: um valor grande e uma frase curta.
typedef Tile = ({String label, String value, String caption});

class Question {
  Question(
    this.key,
    this.title,
    this.answer,
    this.advice,
    this.how,
    this.items, {
    this.percent = false,
    this.marked = -1,
    this.trainKind = '',
    this.trainPhase = '',
    this.verdict = Verdict.unknown,
    this.tile,
    this.scope = '',
    this.facts = const [],
  });
  final String scope; // de que partidas a resposta fala
  final List<String> facts; // números soltos, abaixo das barras
  final Verdict verdict;
  final Tile? tile; // só quando há o que mostrar
  final String key, title, answer, advice, how;
  final List<Bar> items;
  final bool percent;
  final int marked; // o item que merece destaque
  final String trainKind, trainPhase; // o que treinar a partir daqui
}

String decimal(double value) =>
    value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1).replaceAll('.', tr(',', '.'));

String _plural(int n, String one, String many) => '$n ${n == 1 ? one : many}';

double _rate(int errors, int total) => total == 0 ? 0 : (1000 * errors / total).round() / 10;

int _worst(List<Bar> items, {bool lowest = false}) {
  if (items.isEmpty) return -1;
  var best = 0;
  for (var i = 1; i < items.length; i++) {
    if (lowest ? items[i].value < items[best].value : items[i].value > items[best].value) best = i;
  }
  return best;
}

/// Erros a cada 100 lances em cada faixa; faixas com poucos lances ficam de fora.
List<Bar> _rates(
  Iterable<Move> moves,
  String? Function(Move) bucket,
  List<(String, String, String)> labels,
) {
  final total = <String, int>{}, wrong = <String, int>{};
  for (final move in moves) {
    final key = bucket(move);
    if (key == null) continue;
    total[key] = (total[key] ?? 0) + 1;
    if (move.isError) wrong[key] = (wrong[key] ?? 0) + 1;
  }
  return [
    for (final (key, label, note) in labels)
      if ((total[key] ?? 0) >= _minMoves)
        Bar(label, note, _rate(wrong[key] ?? 0, total[key]!), key),
  ];
}

/// [games] são as analisadas, em qualquer ordem. As respostas olham as [recent] mais
/// recentes, para as partidas antigas não esconderem o que mudou; só a evolução usa todas.
List<Question> patterns(Iterable<Game> games, {String color = '', int? recent}) {
  final all = games.toList()..sort((a, b) => a.playedAt.compareTo(b.playedAt));
  bool wanted(Game g) => color.isEmpty || g.color == color;
  // A janela vale antes da cor, como nas lições.
  final skip = recent == null || all.length <= recent ? 0 : all.length - recent;
  final chosen = all.skip(skip).where(wanted).toList();
  if (chosen.isEmpty) return const [];
  final moves = [for (final g in chosen) ...g.moves];
  return [
    _phases(moves),
    _pieces(moves),
    _speed(chosen),
    _clock(chosen),
    _openings(chosen),
    if (color.isEmpty) _color(chosen),
    _conversion(chosen),
    ?_endings(chosen),
    _progress(all.where(wanted).toList()),
  ];
}

Question _phases(List<Move> moves) {
  final items = _rates(moves, (m) => m.phase, [
    ('opening', tr('Abertura', 'Opening'), tr('até o lance 10', 'up to move 10')),
    ('middlegame', tr('Meio-jogo', 'Middlegame'), tr('depois da abertura', 'after the opening')),
    (
      'endgame',
      tr('Final', 'Endgame'),
      tr(
        'com 6 peças ou menos, sem contar reis e peões',
        '6 pieces or fewer, not counting kings and pawns',
      ),
    ),
  ]);
  final tips = {
    'opening': tr(
      'Priorize desenvolvimento e roque. Decorar variantes ajuda menos que isso.',
      'Put development and castling first. Memorizing lines helps less than that.',
    ),
    'middlegame': tr(
      'É a fase das táticas. Antes de cada lance, veja os xeques e as capturas do '
          'adversário.',
      "This is where tactics live. Before each move, look at your opponent's checks and captures.",
    ),
    'endgame': tr(
      'Estude o básico: rei ativo, oposição e finais de torre.',
      'Study the basics: active king, opposition and rook endgames.',
    ),
  };
  final names = {
    'opening': tr('na abertura', 'in the opening'),
    'middlegame': tr('no meio-jogo', 'in the middlegame'),
    'endgame': tr('no final', 'in the endgame'),
  };
  var answer = tr(
    'Ainda não há lances suficientes para comparar as fases.',
    'Not enough moves yet to compare the phases.',
  );
  var advice = '', phase = '';
  var verdict = Verdict.unknown;
  Tile? tile;
  if (items.length >= 2) {
    final ordered = [...items]..sort((a, b) => b.value.compareTo(a.value));
    final top = ordered[0], second = ordered[1];
    final even = second.value > 0 && top.value < second.value * 1.1;
    verdict = even || top.value == 0 ? Verdict.ok : Verdict.problem;
    if (verdict == Verdict.problem) {
      final name = items.firstWhere((i) => i.key == top.key).label;
      tile = (
        label: tr('Fase', 'Phase'),
        value: name,
        caption: tr('onde você mais erra', 'where you err the most'),
      );
    }
    answer = even
        ? tr(
            'Você erra quase igual ${names[top.key]} e ${names[second.key]}.',
            'You err about the same ${names[top.key]} and ${names[second.key]}.',
          )
        : tr(
            'Você erra mais ${names[top.key]}: ${decimal(top.value)} a cada 100 lances.',
            'You err more ${names[top.key]}: ${decimal(top.value)} per 100 moves.',
          );
    advice = tips[top.key]!;
    phase = top.key;
  }
  return Question(
    'phases',
    tr('Fase da partida', 'Game phase'),
    answer,
    advice,
    _howRate,
    items,
    marked: _worst(items),
    trainPhase: phase,
    verdict: verdict,
    tile: tile,
  );
}

Question _pieces(List<Move> moves) {
  final hung = [
    for (final m in moves)
      if (m.isError &&
          (m.kind == 'hung_piece' || m.kind == 'ignored_threat') &&
          names.containsKey(m.detail['piece']))
        m,
  ];
  final counts = <String, int>{};
  for (final m in hung) {
    final piece = m.detail['piece'] as String;
    counts[piece] = (counts[piece] ?? 0) + 1;
  }
  final ordered = counts.entries.toList()..sort((a, b) => b.value - a.value);
  final total = hung.length;
  final items = [
    for (final e in ordered)
      Bar(
        '${names[e.key]!.$1[0].toUpperCase()}${names[e.key]!.$1.substring(1)}',
        _plural(e.value, tr('vez', 'time'), tr('vezes', 'times')),
        (100 * e.value / total).roundToDouble(),
      ),
  ];
  var answer = tr(
        'Ainda há poucas peças penduradas para comparar.',
        'Too few hanging pieces to compare yet.',
      ),
      advice = '';
  if (total >= _minCount) {
    final top = ordered.first;
    answer = tr(
      'Você pendura mais ${noun(top.key, 'o')}: ${top.value} de $total vezes.',
      'The piece you hang most is ${noun(top.key, 'o')}: ${top.value} of $total times.',
    );
    final moved = hung.where((m) => m.detail['moved_there'] == true).length;
    advice = moved * 2 >= total
        ? tr(
            'Em $moved de $total, você mesmo levou a peça até lá. Antes de soltar, conte quem '
                'ataca e quem defende a casa de destino.',
            'In $moved of $total, you moved the piece there yourself. Before letting go, count '
                'who attacks and who defends the square.',
          )
        : tr(
            'Em ${total - moved} de $total, a peça ficou para trás. Depois de cada lance do '
                'adversário, veja o que ele passou a atacar.',
            'In ${total - moved} of $total, the piece was left behind. After each of your '
                "opponent's moves, see what it now attacks.",
          );
  }
  return Question(
    'pieces',
    tr('Peças penduradas', 'Hanging pieces'),
    answer,
    advice,
    tr(
      'Divide os erros de peça perdida pelo tipo da peça.',
      'Splits your lost-piece errors by the kind of piece.',
    ),
    items,
    percent: true,
    marked: _worst(items),
    trainKind: total >= _minCount ? 'hung_piece' : '',
    verdict: total >= _minCount ? Verdict.problem : Verdict.unknown,
    tile: total >= _minCount
        ? (
            label: tr('Peças penduradas', 'Hanging pieces'),
            value: items.first.label,
            caption: tr(
              '${ordered.first.value} de $total vezes',
              '${ordered.first.value} of $total times',
            ),
          )
        : null,
  );
}

/// O ritmo mais jogado. As contas de tempo olham só ele: 5 segundos numa partida de 1 minuto
/// e numa de 10 não são a mesma pressa.
typedef _Rhythm = ({List<Game> games, int base, String label});

bool _timed(Game g) => (g.baseSeconds ?? 0) > 0 && g.moves.any((m) => m.clockBefore != null);

_Rhythm? _rhythm(List<Game> games) {
  final groups = <(int, int), List<Game>>{};
  for (final g in games.where(_timed)) {
    groups.putIfAbsent((g.baseSeconds!, g.increment), () => []).add(g);
  }
  if (groups.isEmpty) return null;
  // As partidas vêm da mais antiga à mais nova: no empate fica o ritmo da mais recente.
  final top = groups.values.reduce(
    (a, b) =>
        b.length > a.length || (b.length == a.length && b.last.playedAt.isAfter(a.last.playedAt))
        ? b
        : a,
  );
  final base = top.first.baseSeconds!, increment = top.first.increment;
  final name = switch (top.last.timeClass) {
    'bullet' || 'ultraBullet' => 'Bullet',
    'blitz' => tr('Blitz', 'Blitz'),
    'rapid' => tr('Rápida', 'Rapid'),
    'classical' => tr('Clássica', 'Classical'),
    _ => '',
  };
  final time = '${_duration(base.toDouble())}${increment > 0 ? ' +$increment s' : ''}';
  final count = _plural(top.length, tr('partida', 'game'), tr('partidas', 'games'));
  return (games: top, base: base, label: [if (name.isNotEmpty) name, time, count].join(' · '));
}

/// "6 s", "0,5 s", "2 min 50 s".
String _duration(double seconds) {
  if (seconds < 3) return '${decimal((seconds * 10).round() / 10)} s';
  final whole = seconds.round();
  if (whole < 60) return '$whole s';
  return whole % 60 == 0 ? '${whole ~/ 60} min' : '${whole ~/ 60} min ${whole % 60} s';
}

double _median(List<double> values) {
  final sorted = [...values]..sort();
  final half = sorted.length ~/ 2;
  return sorted.length.isOdd ? sorted[half] : (sorted[half - 1] + sorted[half]) / 2;
}

Question _speed(List<Game> games) {
  final rhythm = _rhythm(games);
  final base = rhythm?.base ?? 600;
  // Numa partida de 10 minutos: menos de 5 s é rápido, 20 s ou mais é pensado.
  final fast = base / 120, slow = base / 30;
  final moves = [for (final g in rhythm?.games ?? const <Game>[]) ...g.moves];
  final items = _rates(
    moves,
    (m) => m.secondsSpent == null
        ? null
        : m.secondsSpent! < fast
        ? 'fast'
        : m.secondsSpent! < slow
        ? 'mid'
        : 'slow',
    [
      (
        'fast',
        tr('Menos de ${_duration(fast)}', 'Under ${_duration(fast)}'),
        tr('lances rápidos', 'quick moves'),
      ),
      (
        'mid',
        tr(
          'De ${_duration(fast)} a ${_duration(slow)}',
          '${_duration(fast)} to ${_duration(slow)}',
        ),
        tr('um tempo de conferência', 'time to double-check'),
      ),
      (
        'slow',
        tr('${_duration(slow)} ou mais', '${_duration(slow)} or more'),
        tr('lances pensados', 'thought-out moves'),
      ),
    ],
  );
  final values = {for (final i in items) i.key: i.value};
  var answer = tr(
        'Ainda não há lances suficientes para comparar.',
        'Not enough moves yet to compare.',
      ),
      advice = '';
  var verdict = Verdict.unknown;
  var marked = _worst(items);
  Tile? tile;
  final facts = <String>[];
  final blunders = [
    for (final m in moves)
      if (m.severity == 'blunder' && m.secondsSpent != null && m.clockBefore != null) m,
  ];
  final calm = values['mid'] ?? values['slow'];
  final rushing = (values['fast'] ?? 0) >= (calm ?? double.infinity) * _clearRatio && calm! > 0;
  final spent = blunders.length < _minCount
      ? null
      : _median([for (final m in blunders) m.secondsSpent!]);
  // Pouco pensado para o ritmo, e com mais da metade do relógio ainda na mão.
  final early =
      spent != null &&
      spent < base / 40 &&
      _median([for (final m in blunders) m.clockBefore! / base]) > 0.5;
  if (rushing) {
    final ratio = decimal(values['fast']! / calm);
    verdict = Verdict.problem;
    tile = (
      label: tr('Pressa', 'Rushing'),
      value: '$ratio×',
      caption: tr('mais erros nos lances rápidos', 'more errors on quick moves'),
    );
    answer = tr(
      'Sim: nos lances rápidos você erra $ratio vezes mais.',
      'Yes: on quick moves you err $ratio times more.',
    );
    advice = tr(
      'Segure a mão por ${_duration(fast)} e olhe as capturas do adversário.',
      "Hold your hand for ${_duration(fast)} and look at your opponent's captures.",
    );
  } else if (early) {
    verdict = Verdict.problem;
    marked = -1;
    tile = (
      label: tr('Pressa', 'Rushing'),
      value: _duration(spent),
      caption: tr(
        'pensados antes de um erro grave, numa partida de ${_duration(base.toDouble())}',
        'of thought before a blunder, in a ${_duration(base.toDouble())} game',
      ),
    );
    answer = tr(
      'Antes de um erro grave você pensa ${_duration(spent)}, ainda com mais da metade do '
          'relógio.',
      'Before a blunder you think for ${_duration(spent)}, with more than half of your clock left.',
    );
    advice = tr(
      'Quando a posição complicar, pare: há tempo. Veja os xeques e as capturas do adversário.',
      "When the position gets sharp, stop: you have time. Look at your opponent's checks and "
          'captures.',
    );
    if ((calm ?? 0) > (values['fast'] ?? 100)) {
      facts.add(
        tr(
          'Você erra mais nos lances demorados porque são os difíceis.',
          'You err more on slow moves because those are the hard ones.',
        ),
      );
    }
  } else if (values.containsKey('fast') && calm != null) {
    verdict = Verdict.ok;
    answer = tr(
      'Pressa não é o que mais pesa: você erra também quando para e pensa.',
      "Rushing isn't the main issue: you also err when you stop and think.",
    );
    advice = tr(
      'Use o tempo para uma pergunta fixa: o que ele captura se eu jogar isso?',
      'Spend that time on one fixed question: what can they take if I play this?',
    );
  }
  return Question(
    'speed',
    tr('Pressa', 'Rushing'),
    answer,
    advice,
    tr(
      '$_howRate Separados pelo tempo gasto no lance, no ritmo que você mais joga.',
      '$_howRate Split by the time spent on the move, in the time control you play most.',
    ),
    items,
    marked: marked,
    verdict: verdict,
    tile: tile,
    scope: rhythm?.label ?? '',
    facts: facts,
  );
}

final _clockTag = RegExp(r'\[%clk (\d+):(\d+):([\d.]+)\]');

/// Quanto durou a partida, pelos dois últimos relógios. Nulo sem eles.
double? _length(Game game) {
  final tags = _clockTag.allMatches(game.pgn).toList();
  if (tags.length < 2) return null;
  double seconds(RegExpMatch t) =>
      int.parse(t[1]!) * 3600 + int.parse(t[2]!) * 60 + (double.tryParse(t[3]!) ?? 0);
  final used =
      2.0 * game.baseSeconds! +
      game.increment * tags.length -
      seconds(tags.last) -
      seconds(tags[tags.length - 2]);
  return used > 0 ? used : null;
}

/// Parte do relógio que sobrou quando a partida acabou.
double? _left(Game game) {
  final last = game.moves.lastOrNull;
  if (last?.clockBefore == null || last?.secondsSpent == null) return null;
  final after = last!.clockBefore! - last.secondsSpent! + game.increment;
  return (after / game.baseSeconds!).clamp(0, 1).toDouble();
}

/// Derrota em que o relógio não foi o motivo.
bool _lostOnBoard(Game game) {
  final how = _termination.firstMatch(game.pgn)?[1]?.toLowerCase() ?? '';
  return game.result == 'loss' && !how.contains('on time') && !how.contains('abandoned');
}

Question _clock(List<Game> games) {
  final rhythm = _rhythm(games);
  final mine = rhythm?.games ?? const <Game>[];
  final bucket = <Move, String>{
    for (final g in mine)
      for (final m in g.moves)
        if (m.clockBefore != null)
          m: m.clockBefore! / g.baseSeconds! >= 0.5
              ? 'high'
              : m.clockBefore! / g.baseSeconds! >= 0.2
              ? 'mid'
              : 'low',
  };
  final left = tr('do tempo inicial no relógio', 'of the starting time left');
  var items = _rates(bucket.keys, (m) => bucket[m], [
    ('high', tr('Mais da metade', 'More than half'), left),
    ('mid', tr('De 20% a 50%', '20% to 50%'), left),
    ('low', tr('Menos de 20%', 'Under 20%'), left),
  ]);
  final values = {for (final i in items) i.key: i.value};
  var answer = tr(
        'Ainda não há lances suficientes em cada faixa de tempo.',
        'Not enough moves in each time range yet.',
      ),
      advice = '',
      how = tr(
        '$_howRate O tempo é o que havia quando você começou a pensar no lance.',
        '$_howRate The time is what you had when you started thinking about the move.',
      );
  var verdict = Verdict.unknown;
  var percent = false;
  var marked = _worst(items);
  Tile? tile;
  final facts = <String>[];
  final short = values['low'] ?? values['mid'], calm = values['high'];
  final pressed = short != null && calm != null && calm > 0 && short >= calm * _clearRatio;
  final lost = [for (final g in mine.where(_lostOnBoard)) ?_left(g)];
  if (pressed) {
    final label = values.containsKey('low')
        ? tr('menos de 20%', 'under 20%')
        : tr('menos da metade', 'under half');
    final ratio = decimal(short / calm);
    verdict = Verdict.problem;
    tile = (
      label: tr('Relógio', 'Clock'),
      value: '$ratio×',
      caption: tr('mais erros com $label do tempo', 'more errors with $label of your time'),
    );
    answer = tr(
      'O relógio pesa: com $label do tempo, você erra $ratio vezes mais.',
      'The clock matters: with $label of your time, you err $ratio times more.',
    );
    advice = tr(
      'Gaste menos nos lances fáceis do começo. Jogar com incremento também ajuda.',
      'Spend less on the easy early moves. Playing with increment helps too.',
    );
  } else if (lost.length >= _minCount) {
    final half = lost.where((v) => v > 0.5).length;
    final some = lost.where((v) => v >= 0.2 && v <= 0.5).length;
    final total = lost.length;
    Bar bar(String label, int n) => Bar(
      label,
      tr('$n de $total derrotas', '$n of $total losses'),
      (100 * n / total).roundToDouble(),
    );
    items = [
      bar(tr('Sobrou mais da metade', 'More than half left'), half),
      bar(tr('Sobrou de 20% a 50%', '20% to 50% left'), some),
      bar(tr('Sobrou menos de 20%', 'Under 20% left'), total - half - some),
    ];
    percent = true;
    how = tr(
      'Quanto do relógio sobrava no fim das derrotas que não foram por tempo nem abandono.',
      'How much clock was left at the end of losses that were not on time or abandoned.',
    );
    final typical = (100 * _median(lost)).round();
    if (_median(lost) > 0.5) {
      verdict = Verdict.problem;
      marked = 0;
      tile = (
        label: tr('Relógio', 'Clock'),
        value: '$typical%',
        caption: tr('do tempo ainda sobrando quando você perde', 'of your time left when you lose'),
      );
      answer = tr(
        'Dava para pensar mais: em $half de $total derrotas sem ser por tempo, sobrou mais da '
            'metade do relógio.',
        'There was time to think: in $half of $total losses not on time, more than half of the '
            'clock was left.',
      );
      advice = tr(
        'Nos lances com xeque ou captura no ar, gaste o tempo que está sobrando.',
        'When checks or captures are around, spend the time you have left over.',
      );
    } else {
      verdict = Verdict.ok;
      marked = -1;
      answer = tr(
        'Nas derrotas você usa o relógio: costumam sobrar $typical% do tempo.',
        'In your losses you use the clock: typically $typical% of the time is left.',
      );
    }
  } else if (calm != null && short != null) {
    verdict = Verdict.ok;
    if (calm > 0 && short <= calm / _clearRatio) {
      answer = tr(
        'O relógio não é o seu problema: você erra menos quando o tempo aperta.',
        "The clock isn't your problem: you err less when time is short.",
      );
    } else {
      answer = tr(
        'Você erra quase o mesmo com muito ou pouco tempo.',
        'You err about the same with plenty or little time.',
      );
    }
    advice = tr(
      'O problema está no que você confere antes de jogar, não na pressa.',
      'The issue is what you check before moving, not the hurry.',
    );
  }
  if (rhythm != null && verdict != Verdict.unknown) {
    final used = [
      for (final g in mine)
        if (_left(g) case final rest?) (1 - rest) * rhythm.base,
    ];
    final won = [for (final g in mine.where((g) => g.result == 'win')) ?_left(g)];
    final long = [for (final g in mine) ?_length(g)];
    final initial = _duration(rhythm.base.toDouble());
    if (used.isNotEmpty) {
      facts.add(
        tr(
          'Você costuma usar ${_duration(_median(used))} dos seus $initial.',
          'You typically use ${_duration(_median(used))} of your $initial.',
        ),
      );
    }
    if (won.length >= _minCount) {
      final typical = (100 * _median(won)).round();
      facts.add(tr('Nas vitórias sobram $typical%.', 'In wins, $typical% is left.'));
    }
    if (long.isNotEmpty) {
      facts.add(
        tr(
          'A partida inteira costuma durar ${_duration(_median(long))}.',
          'A whole game typically lasts ${_duration(_median(long))}.',
        ),
      );
    }
  }
  return Question(
    'clock',
    tr('Relógio', 'Clock'),
    answer,
    advice,
    how,
    items,
    percent: percent,
    marked: marked,
    verdict: verdict,
    tile: tile,
    scope: rhythm?.label ?? '',
    facts: facts,
  );
}

/// Chance de vitória quando a abertura termina.
double? openingExit(Game game) {
  if (game.moves.isEmpty) return null;
  for (final move in game.moves) {
    if (move.phase != 'opening') return move.winBefore;
  }
  return game.moves.last.winAfter;
}

Question _openings(List<Game> games) {
  final groups = <(String, String), List<double>>{};
  for (final g in games) {
    final exit = openingExit(g);
    if (g.opening.isNotEmpty && exit != null) {
      groups.putIfAbsent((g.opening, g.color), () => []).add(exit);
    }
  }
  final rows = [
    for (final e in groups.entries)
      if (e.value.length >= _minOpeningGames)
        Bar(
          openingName(e.key.$1),
          tr(
            'de ${e.key.$2 == 'white' ? 'brancas' : 'pretas'}, ${e.value.length} partidas',
            'as ${e.key.$2 == 'white' ? 'White' : 'Black'}, ${e.value.length} games',
          ),
          (e.value.reduce((a, b) => a + b) / e.value.length).roundToDouble(),
        ),
  ]..sort((a, b) => a.value.compareTo(b.value));
  var answer = tr(
    'Ainda não há partidas suficientes na mesma abertura para comparar.',
    'Not enough games in the same opening to compare yet.',
  );
  var advice = tr(
    'Cada abertura precisa de pelo menos $_minOpeningGames partidas analisadas.',
    'Each opening needs at least $_minOpeningGames analysed games.',
  );
  var marked = -1;
  var verdict = Verdict.unknown;
  Tile? tile;
  if (rows.isNotEmpty && rows.first.value >= 48) {
    verdict = Verdict.ok;
    answer = tr('Nenhuma abertura está te prejudicando.', 'No opening is hurting you.');
    advice = tr(
      'Você chega ao meio-jogo equilibrado. Seu ganho está em outro lugar.',
      'You reach the middlegame on equal terms. Your gains are elsewhere.',
    );
  } else if (rows.isNotEmpty) {
    final worst = rows.first;
    final article = worst.label.startsWith('Defesa') || worst.label.startsWith('Abertu')
        ? 'Na'
        : const ['Gambito', 'Sistema', 'Ataque'].any(worst.label.startsWith)
        ? 'No'
        : 'Em';
    answer = tr(
      '$article ${worst.label} você sai com ${decimal(worst.value)}% de chance '
          'de vitória.',
      'In the ${worst.label} you come out with a ${decimal(worst.value)}% winning chance.',
    );
    advice = tr(
      'Reveja os primeiros dez lances dessa abertura. Escolha um só jeito e repita.',
      'Review the first ten moves of this opening. Pick one setup and repeat it.',
    );
    marked = 0;
    verdict = Verdict.problem;
    tile = (
      label: tr('Aberturas', 'Openings'),
      value: '${decimal(worst.value)}%',
      caption: tr('de chance ao sair: ${worst.label}', 'chance after: ${worst.label}'),
    );
  }
  return Question(
    'openings',
    tr('Aberturas', 'Openings'),
    answer,
    advice,
    tr(
      'Chance média de vitória, segundo o Stockfish, quando a abertura termina (por volta do '
          'lance 10). 50% é equilíbrio.',
      'Average winning chance, per Stockfish, when the opening ends (around move 10). 50% is '
          'equal.',
    ),
    rows.take(8).toList(),
    percent: true,
    marked: marked,
    verdict: verdict,
    tile: tile,
  );
}

Question _color(List<Game> games) {
  final items = <Bar>[];
  for (final (key, label) in [
    ('white', tr('Brancas', 'White')),
    ('black', tr('Pretas', 'Black')),
  ]) {
    final mine = games.where((g) => g.color == key).toList();
    if (mine.length < _minCount) continue;
    final wins = mine.where((g) => g.result == 'win').length;
    items.add(
      Bar(
        label,
        tr('${mine.length} partidas', '${mine.length} games'),
        (100 * wins / mine.length).roundToDouble(),
      ),
    );
  }
  var answer = tr(
        'Ainda não há partidas suficientes das duas cores.',
        'Not enough games with both colors yet.',
      ),
      advice = '';
  var marked = -1;
  var verdict = Verdict.unknown;
  Tile? tile;
  if (items.length == 2) {
    final ordered = [...items]..sort((a, b) => a.value.compareTo(b.value));
    final worst = ordered[0], best = ordered[1];
    verdict = Verdict.ok;
    if (best.value - worst.value < 7) {
      answer = tr(
        'Vai quase igual: ${decimal(worst.value)}% e ${decimal(best.value)}% de vitórias.',
        'About the same: ${decimal(worst.value)}% and ${decimal(best.value)}% wins.',
      );
      advice = tr(
        'A cor não é o seu problema. Foque no erro que mais se repete.',
        "Color isn't your problem. Focus on the error you repeat most.",
      );
    } else {
      // Em inglês a cor continua com maiúscula.
      final name = tr(worst.label.toLowerCase(), worst.label);
      answer = tr(
        'Você vai pior de $name: ${decimal(worst.value)}% de vitórias.',
        'You do worse as $name: ${decimal(worst.value)}% wins.',
      );
      advice = tr(
        'Escolha uma só resposta de $name e repita até decorar.',
        'Pick a single setup as $name and repeat it until it sticks.',
      );
      marked = items.indexOf(worst);
      verdict = Verdict.problem;
      tile = (
        label: tr('De $name', 'As $name'),
        value: '${decimal(worst.value)}%',
        caption: tr(
          'de vitórias (${best.label.toLowerCase()}: ${decimal(best.value)}%)',
          'wins (${best.label}: ${decimal(best.value)}%)',
        ),
      );
    }
  }
  return Question(
    'color',
    tr('Brancas e pretas', 'White and Black'),
    answer,
    advice,
    tr(
      'Vitórias em cada cor, nas partidas recentes. Empate não conta como vitória.',
      'Wins with each color, in your recent games. A draw does not count as a win.',
    ),
    items,
    percent: true,
    marked: marked,
    verdict: verdict,
    tile: tile,
  );
}

Question _conversion(List<Game> games) {
  var total = 0, lost = 0;
  final counts = {'win': 0, 'draw': 0, 'loss': 0};
  final turning = <String, int>{};
  for (final game in games) {
    final first = game.moves.indexWhere((m) => m.winBefore >= _winning);
    if (first < 0) continue;
    total++;
    counts[game.result] = (counts[game.result] ?? 0) + 1;
    if (game.result == 'win') continue;
    lost++;
    final wrong = game.moves.skip(first).where((m) => m.isError).firstOrNull;
    if (wrong != null) turning[wrong.kind] = (turning[wrong.kind] ?? 0) + 1;
  }
  final items = [
    if (total > 0)
      for (final (key, label) in [
        ('win', tr('Venceu', 'Won')),
        ('draw', tr('Empatou', 'Drew')),
        ('loss', tr('Perdeu', 'Lost')),
      ])
        Bar(
          label,
          tr('${counts[key]} de $total', '${counts[key]} of $total'),
          (100 * counts[key]! / total).roundToDouble(),
        ),
  ];
  var answer = tr(
    'Ainda há poucas partidas em que você ficou ganhando.',
    'Too few games where you were winning yet.',
  );
  var advice = tr(
    'Com $_minCount delas já dá para tirar uma conclusão.',
    'With $_minCount of them we can draw a conclusion.',
  );
  var kind = '';
  if (total >= _minCount && lost == 0) {
    answer = tr(
      'Você venceu as $total partidas em que ficou ganhando.',
      'You won all $total games where you were winning.',
    );
    advice = tr(
      'Seu ganho está em chegar mais vezes a essas posições.',
      'Your gains are in reaching those positions more often.',
    );
  } else if (total >= _minCount) {
    answer = tr(
      '$lost de $total partidas ganhas não terminaram em vitória.',
      '$lost of $total winning games did not end in a win.',
    );
    advice = tr(
      'Quando estiver ganhando, pare antes de cada lance e veja o que o adversário pode '
          'fazer.',
      'When you are winning, stop before each move and see what your opponent can do.',
    );
    if (turning.isNotEmpty) {
      kind = (turning.entries.toList()..sort((a, b) => b.value - a.value)).first.key;
      final lesson = lessons[kind]!;
      advice = tr(
        'O que mais derruba essas partidas: ${lesson.title.toLowerCase()}. '
            'Pergunte antes de jogar: ${lesson.question}',
        'What sinks these games most: ${lesson.title.toLowerCase()}. '
            'Ask before moving: ${lesson.question}',
      );
    }
  }
  return Question(
    'conversion',
    tr('Partidas ganhas', 'Winning games'),
    answer,
    advice,
    tr(
      'Partidas em que sua chance de vitória chegou a $_winning% ou mais, e como terminaram.',
      'Games where your winning chance reached $_winning% or more, and how they ended.',
    ),
    items,
    percent: true,
    marked: lost > 0 ? items.length - 1 : -1,
    trainKind: kind,
    verdict: total < _minCount
        ? Verdict.unknown
        : lost == 0
        ? Verdict.ok
        : Verdict.problem,
    tile: total >= _minCount && lost > 0
        ? (
            label: tr('Partidas ganhas', 'Winning games'),
            value: tr('$lost de $total', '$lost of $total'),
            caption: tr('deixaram de ser vitória', 'slipped away'),
          )
        : null,
  );
}

final _termination = RegExp(r'^\[Termination "([^"]*)"\]', multiLine: true);

/// Nulo quando nenhum motivo é reconhecido: "Outro" sozinho não diz nada.
Question? _endings(List<Game> games) {
  // O trecho do PGN, o nome na tela, a legenda do bloco e o conselho.
  final endings = [
    (
      'checkmate',
      tr('Xeque-mate', 'Checkmate'),
      tr('por xeque-mate', 'by checkmate'),
      tr(
        'Antes de cada lance, veja quais xeques o adversário vai ter.',
        'Before each move, see which checks your opponent will have.',
      ),
    ),
    (
      'resignation',
      tr('Você desistiu', 'You resigned'),
      tr('por desistência', 'by resignation'),
      tr(
        'Desistências costumam vir depois de perder material. Reduza as peças '
            'penduradas e elas caem junto.',
        'Resignations usually come after losing material. Hang fewer pieces and they drop too.',
      ),
    ),
    (
      'on time',
      tr('Tempo esgotado', 'Out of time'),
      tr('no tempo', 'on time'),
      tr(
        'Jogue os lances óbvios sem hesitar, ou prefira ritmo com incremento.',
        'Play obvious moves without hesitating, or prefer a time control with increment.',
      ),
    ),
    (
      'abandoned',
      tr('Partida abandonada', 'Game abandoned'),
      tr('por abandono', 'by abandonment'),
      '',
    ),
  ];
  final other = tr('Outro', 'Other');
  final counts = <String, int>{};
  var total = 0;
  for (final game in games.where((g) => g.result == 'loss')) {
    final how = _termination.firstMatch(game.pgn)?[1]?.toLowerCase() ?? '';
    final label = endings.where((e) => how.contains(e.$1)).firstOrNull?.$2 ?? other;
    counts[label] = (counts[label] ?? 0) + 1;
    total++;
  }
  final ordered = counts.entries.toList()..sort((a, b) => b.value - a.value);
  final top = ordered.where((e) => e.key != other).firstOrNull;
  if (top == null) return null;
  final ending = endings.firstWhere((e) => e.$2 == top.key);
  final items = [
    for (final e in ordered)
      Bar(
        e.key,
        tr('${e.value} de $total', '${e.value} of $total'),
        (100 * e.value / total).roundToDouble(),
      ),
  ];
  var answer = tr('Ainda há poucas derrotas para comparar.', 'Too few losses to compare yet.');
  var advice = '';
  if (total >= _minCount) {
    answer = tr(
      '${top.key}: ${top.value} de $total derrotas.',
      '${top.key}: ${top.value} of $total losses.',
    );
    advice = ending.$4;
  }
  return Question(
    'endings',
    tr('Como você perde', 'How you lose'),
    answer,
    advice,
    tr(
      'O motivo do fim de cada derrota, como o site registrou.',
      'Why each loss ended, as recorded by the site.',
    ),
    items,
    percent: true,
    marked: total >= _minCount ? items.indexWhere((i) => i.label == top.key) : -1,
    verdict: total >= _minCount ? Verdict.problem : Verdict.unknown,
    tile: total >= _minCount
        ? (
            label: tr('Derrotas', 'Losses'),
            value: tr('${top.value} de $total', '${top.value} of $total'),
            caption: ending.$3,
          )
        : null,
  );
}

Question _progress(List<Game> games) {
  final months = <String, List<Game>>{};
  for (final g in games) {
    final day = g.playedAt.toLocal();
    months.putIfAbsent('${day.month.toString().padLeft(2, '0')}/${day.year}', () => []).add(g);
  }
  int errors(Iterable<Game> part) =>
      part.fold(0, (n, g) => n + g.moves.where((m) => m.isError).length);
  int total(Iterable<Game> part) => part.fold(0, (n, g) => n + g.moves.length);
  final items = [
    for (final e in months.entries)
      if (total(e.value) >= _minMoves)
        Bar(
          e.key,
          _plural(e.value.length, tr('partida', 'game'), tr('partidas', 'games')),
          _rate(errors(e.value), total(e.value)),
        ),
  ];
  var answer = tr(
    'Ainda é cedo para dizer se você está melhorando.',
    "It's too early to say whether you are improving.",
  );
  var advice = tr(
    'Com $_minTrendGames partidas analisadas já dá para comparar.',
    'With $_minTrendGames analysed games we can compare.',
  );
  var verdict = Verdict.unknown;
  Tile? tile;
  if (games.length >= _minTrendGames) {
    final half = games.length ~/ 2;
    final before = games.take(half), after = games.skip(half);
    final old = _rate(errors(before), total(before)), now = _rate(errors(after), total(after));
    final detail = tr(
      'de ${decimal(old)} para ${decimal(now)} erros a cada 100 lances',
      'from ${decimal(old)} to ${decimal(now)} errors per 100 moves',
    );
    advice = tr(
      'Escolha um só tipo de erro para vigiar nas próximas dez partidas.',
      'Pick a single kind of error to watch over your next ten games.',
    );
    var trend = tr('Estável', 'Steady');
    verdict = Verdict.problem;
    if (now <= old * (1 - _trendRatio)) {
      answer = tr('Você está melhorando: $detail.', 'You are improving: $detail.');
      trend = tr('Melhorando', 'Improving');
      verdict = Verdict.ok;
      advice = tr(
        'Continue com o mesmo foco até esse erro sair do primeiro lugar.',
        'Keep the same focus until that error drops from first place.',
      );
    } else if (now >= old * (1 + _trendRatio)) {
      answer = tr('Você ainda não está melhorando: $detail.', "You're not improving yet: $detail.");
      trend = tr('Ainda não melhorou', 'Not improving yet');
    } else {
      answer = tr('Você está estável: $detail.', 'You are steady: $detail.');
    }
    tile = (label: tr('Evolução', 'Progress'), value: trend, caption: detail);
  }
  return Question(
    'progress',
    tr('Evolução', 'Progress'),
    answer,
    advice,
    tr(
      '$_howRate Compara a metade mais antiga das partidas com a mais recente.',
      '$_howRate Compares the older half of your games with the newer half.',
    ),
    items,
    marked: items.length - 1,
    verdict: verdict,
    tile: tile,
  );
}
