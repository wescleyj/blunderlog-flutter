/// Padrões: perguntas sobre como você joga, respondidas com os lances analisados. O mesmo que
/// insights.py, conversion.py e observations.py na versão web.
library;

import 'board.dart';
import 'lessons.dart';
import 'models.dart';

const _minOpeningGames = 3, _minMoves = 30, _minTrendGames = 10, _minCount = 5;
const _clearRatio = 1.25, _trendRatio = 0.10;
const _winning = 80;
const _fast = 5, _slow = 20; // segundos
const _howRate =
    'Erros a cada 100 lances seus. Conta como erro o lance que derruba sua chance de vitória '
    'em 10 pontos ou mais.';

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
  });
  final Verdict verdict;
  final Tile? tile; // só quando há o que mostrar
  final String key, title, answer, advice, how;
  final List<Bar> items;
  final bool percent;
  final int marked; // o item que merece destaque
  final String trainKind, trainPhase; // o que treinar a partir daqui
}

String decimal(double value) =>
    value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1).replaceAll('.', ',');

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

/// [games] são as analisadas, da mais antiga à mais recente ou o contrário: tanto faz.
List<Question> patterns(Iterable<Game> games, {String color = ''}) {
  final chosen = [
    for (final g in games)
      if (color.isEmpty || g.color == color) g,
  ]..sort((a, b) => a.playedAt.compareTo(b.playedAt));
  if (chosen.isEmpty) return const [];
  final moves = [for (final g in chosen) ...g.moves];
  return [
    _phases(moves),
    _pieces(moves),
    _speed(moves),
    _clock(chosen),
    _openings(chosen),
    if (color.isEmpty) _color(chosen),
    _conversion(chosen),
    ?_endings(chosen),
    _progress(chosen),
  ];
}

Question _phases(List<Move> moves) {
  final items = _rates(moves, (m) => m.phase, const [
    ('opening', 'Abertura', 'até o lance 10'),
    ('middlegame', 'Meio-jogo', 'depois da abertura'),
    ('endgame', 'Final', 'com 6 peças ou menos, sem contar reis e peões'),
  ]);
  const tips = {
    'opening': 'Priorize desenvolvimento e roque. Decorar variantes ajuda menos que isso.',
    'middlegame':
        'É a fase das táticas. Antes de cada lance, veja os xeques e as capturas do '
        'adversário.',
    'endgame': 'Estude o básico: rei ativo, oposição e finais de torre.',
  };
  const names = {'opening': 'na abertura', 'middlegame': 'no meio-jogo', 'endgame': 'no final'};
  var answer = 'Ainda não há lances suficientes para comparar as fases.';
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
      tile = (label: 'Fase', value: name, caption: 'onde você mais erra');
    }
    answer = even
        ? 'Você erra quase igual ${names[top.key]} e ${names[second.key]}.'
        : 'Você erra mais ${names[top.key]}: ${decimal(top.value)} a cada 100 lances.';
    advice = tips[top.key]!;
    phase = top.key;
  }
  return Question(
    'phases',
    'Fase da partida',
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
        _plural(e.value, 'vez', 'vezes'),
        (100 * e.value / total).roundToDouble(),
      ),
  ];
  var answer = 'Ainda há poucas peças penduradas para comparar.', advice = '';
  if (total >= _minCount) {
    final top = ordered.first;
    answer = 'Você pendura mais ${noun(top.key, 'o')}: ${top.value} de $total vezes.';
    final moved = hung.where((m) => m.detail['moved_there'] == true).length;
    advice = moved * 2 >= total
        ? 'Em $moved de $total, você mesmo levou a peça até lá. Antes de soltar, conte quem '
              'ataca e quem defende a casa de destino.'
        : 'Em ${total - moved} de $total, a peça ficou para trás. Depois de cada lance do '
              'adversário, veja o que ele passou a atacar.';
  }
  return Question(
    'pieces',
    'Peças penduradas',
    answer,
    advice,
    'Divide os erros de peça perdida pelo tipo da peça.',
    items,
    percent: true,
    marked: _worst(items),
    trainKind: total >= _minCount ? 'hung_piece' : '',
    verdict: total >= _minCount ? Verdict.problem : Verdict.unknown,
    tile: total >= _minCount
        ? (
            label: 'Peças penduradas',
            value: items.first.label,
            caption: '${ordered.first.value} de $total vezes',
          )
        : null,
  );
}

Question _speed(List<Move> moves) {
  final items = _rates(
    moves,
    (m) => m.secondsSpent == null
        ? null
        : m.secondsSpent! < _fast
        ? 'fast'
        : m.secondsSpent! < _slow
        ? 'mid'
        : 'slow',
    const [
      ('fast', 'Menos de $_fast s', 'lances rápidos'),
      ('mid', 'De $_fast a $_slow s', 'um tempo de conferência'),
      ('slow', '$_slow s ou mais', 'lances pensados'),
    ],
  );
  final values = {for (final i in items) i.key: i.value};
  var answer = 'Ainda não há lances suficientes para comparar.', advice = '';
  var verdict = Verdict.unknown;
  Tile? tile;
  if (values.containsKey('fast') && values.length >= 2) {
    final calm = (values['mid'] ?? values['slow'])!;
    verdict = Verdict.ok;
    if (calm > 0 && values['fast']! >= calm * _clearRatio) {
      verdict = Verdict.problem;
      tile = (
        label: 'Pressa',
        value: '${decimal(values['fast']! / calm)}×',
        caption: 'mais erros nos lances rápidos',
      );
      answer = 'Sim: nos lances rápidos você erra ${decimal(values['fast']! / calm)} vezes mais.';
      advice = 'Segure a mão por $_fast segundos e olhe as capturas do adversário.';
    } else {
      answer = 'Pressa não é o que mais pesa: você erra também quando para e pensa.';
      advice = 'Use o tempo para uma pergunta fixa: o que ele captura se eu jogar isso?';
    }
  }
  return Question(
    'speed',
    'Pressa',
    answer,
    advice,
    '$_howRate Separados pelo tempo que você gastou no lance.',
    items,
    marked: _worst(items),
    verdict: verdict,
    tile: tile,
  );
}

Question _clock(List<Game> games) {
  final bucket = <Move, String>{
    for (final g in games)
      if ((g.baseSeconds ?? 0) > 0)
        for (final m in g.moves)
          if (m.clockBefore != null)
            m: m.clockBefore! / g.baseSeconds! >= 0.5
                ? 'high'
                : m.clockBefore! / g.baseSeconds! >= 0.2
                ? 'mid'
                : 'low',
  };
  final items = _rates(bucket.keys, (m) => bucket[m], const [
    ('high', 'Mais da metade', 'do tempo inicial no relógio'),
    ('mid', 'De 20% a 50%', 'do tempo inicial no relógio'),
    ('low', 'Menos de 20%', 'do tempo inicial no relógio'),
  ]);
  final values = {for (final i in items) i.key: i.value};
  var answer = 'Ainda não há lances suficientes em cada faixa de tempo.', advice = '';
  var verdict = Verdict.unknown;
  Tile? tile;
  if (values.containsKey('high') && values.length >= 2) {
    final short = (values['low'] ?? values['mid'])!, calm = values['high']!;
    final label = values.containsKey('low') ? 'menos de 20%' : 'menos da metade';
    verdict = Verdict.ok;
    if (calm > 0 && short >= calm * _clearRatio) {
      verdict = Verdict.problem;
      tile = (
        label: 'Relógio',
        value: '${decimal(short / calm)}×',
        caption: 'mais erros com $label do tempo',
      );
      answer =
          'O relógio pesa: com $label do tempo, você erra ${decimal(short / calm)} vezes mais.';
      advice = 'Gaste menos nos lances fáceis do começo. Jogar com incremento também ajuda.';
    } else if (calm > 0 && short <= calm / _clearRatio) {
      answer = 'O relógio não é o seu problema: você erra menos quando o tempo aperta.';
      advice = 'Use melhor o tempo que você já tem no começo da partida.';
    } else {
      answer = 'Você erra quase o mesmo com muito ou pouco tempo.';
      advice = 'O problema está no que você confere antes de jogar, não na pressa.';
    }
  }
  return Question(
    'clock',
    'Relógio',
    answer,
    advice,
    '$_howRate O tempo é o que havia quando você começou a pensar no lance.',
    items,
    marked: _worst(items),
    verdict: verdict,
    tile: tile,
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
          e.key.$1,
          'de ${e.key.$2 == 'white' ? 'brancas' : 'pretas'}, ${e.value.length} partidas',
          (e.value.reduce((a, b) => a + b) / e.value.length).roundToDouble(),
        ),
  ]..sort((a, b) => a.value.compareTo(b.value));
  var answer = 'Ainda não há partidas suficientes na mesma abertura para comparar.';
  var advice = 'Cada abertura precisa de pelo menos $_minOpeningGames partidas analisadas.';
  var marked = -1;
  var verdict = Verdict.unknown;
  Tile? tile;
  if (rows.isNotEmpty && rows.first.value >= 48) {
    verdict = Verdict.ok;
    answer = 'Nenhuma abertura está te prejudicando.';
    advice = 'Você chega ao meio-jogo equilibrado. Seu ganho está em outro lugar.';
  } else if (rows.isNotEmpty) {
    final worst = rows.first;
    final article = worst.label.startsWith('Defesa') || worst.label.startsWith('Abertu');
    answer =
        '${article ? 'Na' : 'Em'} ${worst.label} você sai com ${decimal(worst.value)}% de chance '
        'de vitória.';
    advice = 'Reveja os primeiros dez lances dessa abertura. Escolha um só jeito e repita.';
    marked = 0;
    verdict = Verdict.problem;
    tile = (
      label: 'Aberturas',
      value: '${decimal(worst.value)}%',
      caption: 'de chance ao sair: ${worst.label}',
    );
  }
  return Question(
    'openings',
    'Aberturas',
    answer,
    advice,
    'Chance média de vitória, segundo o Stockfish, quando a abertura termina (por volta do '
        'lance 10). 50% é equilíbrio.',
    rows.take(8).toList(),
    percent: true,
    marked: marked,
    verdict: verdict,
    tile: tile,
  );
}

Question _color(List<Game> games) {
  final items = <Bar>[];
  for (final (key, label) in const [('white', 'Brancas'), ('black', 'Pretas')]) {
    final mine = games.where((g) => g.color == key).toList();
    if (mine.length < _minCount) continue;
    final wins = mine.where((g) => g.result == 'win').length;
    items.add(Bar(label, '${mine.length} partidas', (100 * wins / mine.length).roundToDouble()));
  }
  var answer = 'Ainda não há partidas suficientes das duas cores.', advice = '';
  var marked = -1;
  var verdict = Verdict.unknown;
  Tile? tile;
  if (items.length == 2) {
    final ordered = [...items]..sort((a, b) => a.value.compareTo(b.value));
    final worst = ordered[0], best = ordered[1];
    verdict = Verdict.ok;
    if (best.value - worst.value < 7) {
      answer = 'Vai quase igual: ${decimal(worst.value)}% e ${decimal(best.value)}% de vitórias.';
      advice = 'A cor não é o seu problema. Foque no erro que mais se repete.';
    } else {
      final name = worst.label.toLowerCase();
      answer = 'Você vai pior de $name: ${decimal(worst.value)}% de vitórias.';
      advice = 'Escolha uma só resposta de $name e repita até decorar.';
      marked = items.indexOf(worst);
      verdict = Verdict.problem;
      tile = (
        label: 'De $name',
        value: '${decimal(worst.value)}%',
        caption: 'de vitórias (${best.label.toLowerCase()}: ${decimal(best.value)}%)',
      );
    }
  }
  return Question(
    'color',
    'Brancas e pretas',
    answer,
    advice,
    'Vitórias em cada cor, entre as partidas analisadas. Empate não conta como vitória.',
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
      for (final (key, label) in const [('win', 'Venceu'), ('draw', 'Empatou'), ('loss', 'Perdeu')])
        Bar(label, '${counts[key]} de $total', (100 * counts[key]! / total).roundToDouble()),
  ];
  var answer = 'Ainda há poucas partidas em que você ficou ganhando.';
  var advice = 'Com $_minCount delas já dá para tirar uma conclusão.';
  var kind = '';
  if (total >= _minCount && lost == 0) {
    answer = 'Você venceu as $total partidas em que ficou ganhando.';
    advice = 'Seu ganho está em chegar mais vezes a essas posições.';
  } else if (total >= _minCount) {
    answer = '$lost de $total partidas ganhas não terminaram em vitória.';
    advice =
        'Quando estiver ganhando, pare antes de cada lance e veja o que o adversário pode '
        'fazer.';
    if (turning.isNotEmpty) {
      kind = (turning.entries.toList()..sort((a, b) => b.value - a.value)).first.key;
      final lesson = lessons[kind]!;
      advice =
          'O que mais derruba essas partidas: ${lesson.title.toLowerCase()}. '
          'Pergunte antes de jogar: ${lesson.question}';
    }
  }
  return Question(
    'conversion',
    'Partidas ganhas',
    answer,
    advice,
    'Partidas em que sua chance de vitória chegou a $_winning% ou mais, e como terminaram.',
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
        ? (label: 'Partidas ganhas', value: '$lost de $total', caption: 'deixaram de ser vitória')
        : null,
  );
}

final _termination = RegExp(r'^\[Termination "([^"]*)"\]', multiLine: true);

/// Nulo quando nenhum motivo é reconhecido: "Outro" sozinho não diz nada.
Question? _endings(List<Game> games) {
  const endings = [
    ('checkmate', 'Xeque-mate'),
    ('resignation', 'Você desistiu'),
    ('on time', 'Tempo esgotado'),
    ('abandoned', 'Partida abandonada'),
  ];
  final counts = <String, int>{};
  var total = 0;
  for (final game in games.where((g) => g.result == 'loss')) {
    final how = _termination.firstMatch(game.pgn)?[1]?.toLowerCase() ?? '';
    final label = endings.where((e) => how.contains(e.$1)).firstOrNull?.$2 ?? 'Outro';
    counts[label] = (counts[label] ?? 0) + 1;
    total++;
  }
  final ordered = counts.entries.toList()..sort((a, b) => b.value - a.value);
  final top = ordered.where((e) => e.key != 'Outro').firstOrNull;
  if (top == null) return null;
  final items = [
    for (final e in ordered)
      Bar(e.key, '${e.value} de $total', (100 * e.value / total).roundToDouble()),
  ];
  var answer = 'Ainda há poucas derrotas para comparar.', advice = '';
  if (total >= _minCount) {
    answer = '${top.key}: ${top.value} de $total derrotas.';
    advice =
        const {
          'Xeque-mate': 'Antes de cada lance, veja quais xeques o adversário vai ter.',
          'Você desistiu':
              'Desistências costumam vir depois de perder material. Reduza as peças '
              'penduradas e elas caem junto.',
          'Tempo esgotado': 'Jogue os lances óbvios sem hesitar, ou prefira ritmo com incremento.',
        }[top.key] ??
        '';
  }
  return Question(
    'endings',
    'Como você perde',
    answer,
    advice,
    'O motivo do fim de cada derrota, como o Chess.com registrou.',
    items,
    percent: true,
    marked: total >= _minCount ? items.indexWhere((i) => i.label == top.key) : -1,
    verdict: total >= _minCount ? Verdict.problem : Verdict.unknown,
    tile: total >= _minCount
        ? (
            label: 'Derrotas',
            value: '${top.value} de $total',
            caption: const {
              'Xeque-mate': 'por xeque-mate',
              'Você desistiu': 'por desistência',
              'Tempo esgotado': 'no tempo',
              'Partida abandonada': 'por abandono',
            }[top.key]!,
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
          _plural(e.value.length, 'partida', 'partidas'),
          _rate(errors(e.value), total(e.value)),
        ),
  ];
  var answer = 'Ainda é cedo para dizer se você está melhorando.';
  var advice = 'Com $_minTrendGames partidas analisadas já dá para comparar.';
  var verdict = Verdict.unknown;
  Tile? tile;
  if (games.length >= _minTrendGames) {
    final half = games.length ~/ 2;
    final before = games.take(half), after = games.skip(half);
    final old = _rate(errors(before), total(before)), now = _rate(errors(after), total(after));
    final detail = 'de ${decimal(old)} para ${decimal(now)} erros a cada 100 lances';
    advice = 'Escolha um só tipo de erro para vigiar nas próximas dez partidas.';
    var trend = 'Estável';
    verdict = Verdict.problem;
    if (now <= old * (1 - _trendRatio)) {
      answer = 'Você está melhorando: $detail.';
      trend = 'Melhorando';
      verdict = Verdict.ok;
      advice = 'Continue com o mesmo foco até esse erro sair do primeiro lugar.';
    } else if (now >= old * (1 + _trendRatio)) {
      answer = 'Você ainda não está melhorando: $detail.';
      trend = 'Ainda não melhorou';
    } else {
      answer = 'Você está estável: $detail.';
    }
    tile = (
      label: 'Evolução',
      value: trend,
      caption: 'de ${decimal(old)} para ${decimal(now)} erros a cada 100 lances',
    );
  }
  return Question(
    'progress',
    'Evolução',
    answer,
    advice,
    '$_howRate Compara a metade mais antiga das partidas com a mais recente.',
    items,
    marked: items.length - 1,
    verdict: verdict,
    tile: tile,
  );
}
