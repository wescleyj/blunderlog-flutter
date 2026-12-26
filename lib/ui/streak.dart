/// A sequência dentro do app e o convite para pôr o rei na tela inicial.
library;

import 'package:flutter/material.dart';

import '../core/king_widget.dart';
import '../core/streak.dart';
import 'king.dart';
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
                ? 'Revise 1 erro para começar uma sequência'
                : state.subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: (state.done / state.goal).clamp(0, 1),
            minHeight: 6,
            borderRadius: BorderRadius.circular(9),
            color: brand,
            backgroundColor: raised,
          ),
          if (record > state.streak) Note('Recorde: $record ${record == 1 ? 'dia' : 'dias'}'),
        ],
      );
    },
  );
}

const goalRule =
    'Conta cada flashcard respondido, certo ou errado, e cada erro seu que você abrir numa '
    'partida. Um só já salva a sequência; a meta é o que deixa o rei radiante.';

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
          selected: goal == value,
          onSelected: (_) => onChanged(goal),
        ),
    ],
  );
}

/// Na primeira vez, o rei pergunta a meta. Fechar sem escolher fica com a que já está marcada.
Future<void> askGoal(BuildContext context, Streak streak) async {
  var goal = streak.goal;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: StatefulBuilder(
          builder: (context, setState) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: ExcludeSemantics(
                  child: CustomPaint(size: KingPainter.size * 1.6, painter: const KingPainter()),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Quantos erros você quer rever por dia?',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const Note(goalRule),
              const SizedBox(height: 8),
              GoalChips(value: goal, onChanged: (v) => setState(() => goal = v)),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Pronto')),
            ],
          ),
        ),
      ),
    ),
  );
  await streak.setGoal(goal);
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
            const Text(
              'Leve o rei para a tela inicial',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const Note('Ele avisa quando falta o treino do dia.'),
            const SizedBox(height: 12),
            Image.asset('assets/widget.png', semanticLabel: 'Prévia do widget'),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Adicionar widget'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Agora não'),
            ),
          ],
        ),
      ),
    ),
  );
  if (add == true) await pinKing();
}
