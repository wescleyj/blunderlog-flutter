/// A sequência dentro do app e o convite para pôr o rei na tela inicial.
library;

import 'package:flutter/material.dart';

import '../core/king_widget.dart';
import '../core/l10n.dart';
import '../core/streak.dart';
import 'theme.dart';
import 'widgets.dart';

class StreakLine extends StatelessWidget {
  const StreakLine(this.streak, {super.key});
  final Streak streak;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: streak,
    builder: (context, _) {
      final now = DateTime.now();
      final state = streak.at(now);
      final record = streak.record;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            state.streak == 0 && state.done == 0
                ? tr('Revise 1 erro para começar uma sequência', 'Review 1 error to start a streak')
                : state.subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: Gap.s),
          LinearProgressIndicator(value: (state.done / state.goal).clamp(0, 1)),
          if (record > state.streak)
            Note(
              tr(
                'Recorde: $record ${record == 1 ? 'dia' : 'dias'}',
                'Best: $record ${record == 1 ? 'day' : 'days'}',
              ),
            ),
        ],
      );
    },
  );
}

String get goalRule => tr(
  'Conta cada flashcard respondido, certo ou errado, e cada erro seu que você abrir numa '
      'partida. Um só já salva a sequência; a meta é o que deixa o rei radiante.',
  'Each flashcard you answer counts, right or wrong, and so does each error you open in a game. '
      'One is enough to keep your streak; the goal is what makes the king beam.',
);

/// Os números que dá para escolher, com o atual marcado.
class GoalChips extends StatelessWidget {
  const GoalChips({super.key, required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    children: [
      for (final goal in goalOptions)
        ChoiceChip(
          label: Text('$goal'),
          showCheckmark: false, // como os outros seletores do app
          selected: goal == value,
          onSelected: (_) => onChanged(goal),
        ),
    ],
  );
}

/// Uma vez só, depois do primeiro dia de meta cumprida.
Future<void> offerKing(BuildContext context, Streak streak) async {
  if (streak.invited || streak.done(DateTime.now()) < streak.goal) return;
  if (!await canInvite() || !context.mounted || streak.invited) return;
  await streak.markInvited();
  if (!context.mounted) return;
  final add = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('Leve o rei para a tela inicial', 'Put the king on your home screen'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            Note(
              tr(
                'Ele avisa quando falta o treino do dia.',
                "He tells you when today's practice is missing.",
              ),
            ),
            const SizedBox(height: 12),
            Image.asset(
              tr('assets/widget.png', 'assets/widget_en.png'),
              semanticLabel: tr('Prévia do widget', 'Widget preview'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(tr('Adicionar widget', 'Add widget')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(tr('Agora não', 'Not now')),
            ),
          ],
        ),
      ),
    ),
  );
  if (add == true) await pinKing();
}
