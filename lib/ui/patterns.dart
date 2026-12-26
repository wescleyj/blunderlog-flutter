/// Padrões: o que mais custa no topo, o resto em blocos; os números abrem ao tocar.
library;

import 'package:flutter/material.dart';

import '../core/board.dart';
import '../core/insights.dart';
import '../core/l10n.dart';
import '../core/lessons.dart';
import '../core/library.dart';
import '../core/patterns.dart';
import 'flashcards.dart';
import 'king.dart';
import 'screens.dart';
import 'theme.dart';
import 'widgets.dart';

const _monthsPt = [
  'jan',
  'fev',
  'mar',
  'abr',
  'mai',
  'jun',
  'jul',
  'ago',
  'set',
  'out',
  'nov',
  'dez', //
];
const _monthsEn = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec', //
];

class Patterns extends StatefulWidget {
  const Patterns(this.library, {super.key});
  final Library library;

  @override
  State<Patterns> createState() => _PatternsState();
}

class _PatternsState extends State<Patterns> {
  String color = '';

  @override
  Widget build(BuildContext context) {
    final insights = widget.library.insights;
    final questions = patterns(insights.games, color: color, recent: insights.recentGames);
    final worst = widget.library.insights.ranking(color: color).firstOrNull;
    final progress = questions.where((q) => q.key == 'progress').firstOrNull;
    final pieces = questions.where((q) => q.key == 'pieces').firstOrNull;
    // Quando o pior erro é a peça pendurada, o destaque já diz qual peça: sem bloco repetido.
    final named = worst?.kind == 'hung_piece' && pieces?.verdict == Verdict.problem;
    final rest = [
      for (final q in questions)
        if (q.key != 'progress' && !(named && q.key == 'pieces')) q,
    ];
    final tiles = [
      for (final q in rest)
        if (q.verdict == Verdict.problem) q,
    ];
    final fine = [
      for (final q in rest)
        if (q.verdict == Verdict.ok) q,
    ];
    final waiting = [
      for (final q in [...rest, ?progress])
        if (q.verdict == Verdict.unknown) q,
    ];
    return ListView(
      padding: Gap.page,
      children: [
        ColorTabs(value: color, onChanged: (c) => setState(() => color = c)),
        SyncStatus(widget.library),
        if (questions.isEmpty)
          Note(
            tr(
              'Os padrões aparecem depois que suas partidas forem analisadas.',
              'Patterns show up after your games are analysed.',
            ),
          )
        else
          const SizedBox(height: Gap.s),
        if (worst != null) _hero(context, worst, named ? pieces : null),
        ..._grid(context, tiles),
        if (progress?.tile != null) _evolution(context, progress!),
        if (fine.isNotEmpty) _quiet(context, Icons.check, fine, tr('sem problema', 'no problem')),
        if (waiting.isNotEmpty)
          _quiet(context, Icons.more_horiz, waiting, tr('juntando dados', 'gathering data')),
      ],
    );
  }

  Widget _card({required VoidCallback onTap, required Widget child}) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(Gap.m), child: child),
    ),
  );

  /// Barras do que não é o destaque: presentes, sem chamar atenção.
  Color _dim(BuildContext context) => Color.lerp(context.colors.raised, context.colors.muted, 0.3)!;

  Widget _head(BuildContext context, String label) => Row(
    children: [
      Expanded(
        child: Text(label, style: TextStyle(color: context.colors.muted, fontSize: 13)),
      ),
      Icon(Icons.chevron_right, color: context.colors.muted, size: 20),
    ],
  );

  /// O erro que mais pesa hoje: o mesmo primeiro lugar das Lições.
  Widget _hero(BuildContext context, KindRank worst, Question? pieces) {
    var title = lessons[worst.kind]!.title;
    var caption = worst.count == 1
        ? tr('1 vez nas suas partidas', '1 time in your games')
        : tr('${worst.count} vezes', '${worst.count} times');
    if (pieces != null) {
      final top = pieces.items.first;
      final feminine = names.values.any((n) => n.$2 && n.$1 == top.label.toLowerCase());
      title = tr(
        '${top.label} pendurad${feminine ? 'a' : 'o'}',
        'Hanging ${top.label.toLowerCase()}',
      );
      caption = pieces.tile!.caption.replaceFirst(
        RegExp(tr(r'vez(es)?$', r'times$')),
        tr('peças que você deixou soltas', 'pieces you left loose'),
      );
    }
    final mood = worst.relapse
        ? Mood.annoyed
        : worst.count > 1
        ? Mood.suspicious
        : Mood.surprised;
    return _card(
      onTap: () => pieces != null
          ? _details(context, [pieces])
          : Navigator.of(context).push(route(LessonScreen(widget.library, worst.kind, color))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _head(context, tr('O que mais te custa', 'What costs you most')),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: context.colors.bad,
                      ),
                    ),
                    Text(caption, style: TextStyle(color: context.colors.muted, fontSize: 13)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              KingFace(mood, height: 58),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () => _train(context, worst.kind),
            child: Text(tr('Treinar', 'Practice')),
          ),
        ],
      ),
    );
  }

  /// Dois blocos por linha; com a letra grande, um.
  List<Widget> _grid(BuildContext context, List<Question> questions) {
    final wide = MediaQuery.textScalerOf(context).scale(10) <= 13;
    final columns = wide ? 2 : 1;
    return [
      for (var i = 0; i < questions.length; i += columns)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = i; j < i + columns; j++) ...[
                if (j > i) const SizedBox(width: 8),
                Expanded(
                  child: j < questions.length
                      ? _tile(context, questions[j])
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
    ];
  }

  Widget _tile(BuildContext context, Question q) => _card(
    onTap: () => _details(context, [q]),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _head(context, q.tile!.label),
        const SizedBox(height: 4),
        Text(q.tile!.value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        Text(q.tile!.caption, style: TextStyle(color: context.colors.muted, fontSize: 12)),
      ],
    ),
  );

  Widget _evolution(BuildContext context, Question q) {
    final tile = q.tile!;
    final last = q.items.length > 3 ? q.items.sublist(q.items.length - 3) : q.items;
    final most = last.fold(1.0, (m, i) => i.value > m ? i.value : m);
    return _card(
      onTap: () => _details(context, [q]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _head(context, tile.label),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tile.value,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: q.verdict == Verdict.ok ? context.colors.good : context.colors.text,
                      ),
                    ),
                    Text(tile.caption, style: const TextStyle(fontSize: 13)),
                  ],
                ),
              ),
              for (final (i, item) in last.indexed)
                _column(
                  context,
                  item,
                  item.value / most,
                  i == last.length - 1 && q.verdict == Verdict.ok
                      ? context.colors.brand
                      : _dim(context),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Uma barra do mês, com o valor em cima e o nome embaixo.
  Widget _column(BuildContext context, Bar item, double height, Color fill) {
    Widget small(String value) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(value, style: TextStyle(color: context.colors.muted, fontSize: 12)),
    );
    final month = int.tryParse(item.label.split('/').first);
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: SizedBox(
        width: 30,
        child: Column(
          children: [
            small(decimal(item.value)),
            Container(
              height: 4 + 30 * height.clamp(0, 1),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(Corner.tiny),
              ),
            ),
            small(month == null ? item.label : tr(_monthsPt[month - 1], _monthsEn[month - 1])),
          ],
        ),
      ),
    );
  }

  /// O que vai bem, ou ainda não dá para dizer: uma linha só, sem disputar atenção.
  Widget _quiet(BuildContext context, IconData icon, List<Question> list, String status) {
    final titles = [for (final (i, q) in list.indexed) i == 0 ? q.title : q.title.toLowerCase()];
    final last = titles.removeLast();
    final subject = titles.isEmpty ? last : '${titles.join(', ')} ${tr('e', 'and')} $last';
    return InkWell(
      onTap: () => _details(context, list),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            children: [
              Icon(icon, color: context.colors.muted, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$subject: $status',
                  style: TextStyle(color: context.colors.muted, fontSize: 13),
                ),
              ),
              Icon(Icons.chevron_right, color: context.colors.muted, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  void _train(BuildContext context, String kind, {String phase = ''}) =>
      Navigator.of(context).push(route(TrainScreen(widget.library, kind, color, phase: phase)));

  /// Os números por trás de um bloco, numa folha que sobe. Dentro dela só vale o contexto dela:
  /// a tela de baixo pode sair antes (um toque no widget leva aos flashcards).
  void _details(BuildContext context, List<Question> list) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: context.colors.surface,
    builder: (sheet) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [for (final q in list) ..._numbers(sheet, q)],
    ),
  );

  List<Widget> _numbers(BuildContext context, Question q) {
    final most = q.percent ? 100.0 : q.items.fold(1.0, (m, i) => i.value > m ? i.value : m);
    final train = q.trainKind.isNotEmpty || q.trainPhase.isNotEmpty;
    return [
      Heading(q.title),
      if (q.scope.isNotEmpty) Note(q.scope),
      Note(q.answer, color: context.colors.text),
      const SizedBox(height: 8),
      for (final (i, item) in q.items.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(item.label)),
                  Text(
                    '${decimal(item.value)}${q.percent ? '%' : ''}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: i == q.marked && q.verdict == Verdict.problem
                          ? context.colors.bad
                          : context.colors.text,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                value: (item.value / most).clamp(0, 1),
                color: i == q.marked && q.verdict == Verdict.problem
                    ? context.colors.bad
                    : _dim(context),
              ),
              Text(item.note, style: TextStyle(color: context.colors.muted, fontSize: 12)),
            ],
          ),
        ),
      if (q.advice.isNotEmpty) Note(q.advice, color: context.colors.text),
      if (q.facts.isNotEmpty) Note(q.facts.join('\n')),
      if (train)
        FilledButton(
          onPressed: () {
            Navigator.of(context).pop();
            if (mounted) _train(this.context, q.trainKind, phase: q.trainPhase);
          },
          child: Text(tr('Treinar', 'Practice')),
        ),
      Note(q.how),
    ];
  }
}
