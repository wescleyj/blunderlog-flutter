/// Padrões: a resposta de cada pergunta à vista; os números abrem ao tocar.
library;

import 'package:flutter/material.dart';

import '../core/library.dart';
import '../core/patterns.dart';
import 'flashcards.dart';
import 'theme.dart';
import 'widgets.dart';

const _groups = [
  ('Onde você erra', ['phases', 'pieces', 'speed', 'clock']),
  ('O que você joga', ['openings', 'color']),
  ('Como termina', ['conversion', 'endings', 'progress']),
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
    final questions = {
      for (final q in patterns(widget.library.insights.games, color: color)) q.key: q,
    };
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        ColorTabs(value: color, onChanged: (c) => setState(() => color = c)),
        SyncStatus(widget.library),
        if (questions.isEmpty)
          const Note('Os padrões aparecem depois que suas partidas forem analisadas.'),
        for (final (title, keys) in _groups)
          if (keys.any(questions.containsKey)) ...[
            Heading(title),
            for (final key in keys)
              if (questions[key] case final question?) _card(context, question),
          ],
      ],
    );
  }

  Widget _card(BuildContext context, Question q) {
    final most = q.percent ? 100.0 : q.items.fold(1.0, (m, i) => i.value > m ? i.value : m);
    final train = q.trainKind.isNotEmpty || q.trainPhase.isNotEmpty;
    return Fold(
      key: ValueKey('${q.key}-$color'),
      subtitle: q.title,
      title: q.answer,
      children: [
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
                        color: i == q.marked ? bad : text,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: (item.value / most).clamp(0, 1),
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(9),
                  backgroundColor: raised,
                  color: i == q.marked ? bad : muted,
                ),
                Text(item.note, style: const TextStyle(color: muted, fontSize: 12)),
              ],
            ),
          ),
        if (q.advice.isNotEmpty) Note(q.advice, color: text),
        if (train)
          FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    TrainScreen(widget.library, q.trainKind, color, phase: q.trainPhase),
              ),
            ),
            child: const Text('Treinar'),
          ),
        Note(q.how),
      ],
    );
  }
}
