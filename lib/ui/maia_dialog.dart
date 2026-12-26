/// A escolha do nível da Maia: a pergunta quando o rating sobe e os botões das Configurações.
library;

import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/library.dart';
import '../core/maia_levels.dart';
import 'widgets.dart';

String _failed() => tr(
  'Não consegui baixar a rede. Sigo com a atual; tente de novo nas Configurações.',
  "Couldn't download the network. Keeping the current one; try again in Settings.",
);

/// Perguntar já conta como oferecido: a resposta "agora não" também vale.
Future<void> offerLevel(BuildContext context, Library library, int level) async {
  await library.offered(level);
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final accepted = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(tr('Seu nível subiu', 'You reached a new level')),
      scrollable: true,
      content: Text(
        tr(
          'Pelo seu rating, você está na faixa de $level (escala do Lichess). Quer que as '
              'próximas lições usem a rede Maia $level no lugar da ${library.maiaLevel}? '
              'Baixa cerca de 1,3 MB.',
          'Your rating puts you around $level (Lichess scale). Use the Maia $level network '
              'for your next lessons instead of ${library.maiaLevel}? It downloads about 1.3 MB.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(tr('Manter ${library.maiaLevel}', 'Keep ${library.maiaLevel}')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(tr('Usar $level', 'Use $level')),
        ),
      ],
    ),
  );
  if (accepted != true) return;
  final done = await library.chooseLevel(level);
  if (messenger == null || !messenger.mounted) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(done ? tr('Maia $level em uso.', 'Maia $level is now in use.') : _failed()),
    ),
  );
}

class MaiaPicker extends StatefulWidget {
  const MaiaPicker(this.library, {super.key});
  final Library library;

  @override
  State<MaiaPicker> createState() => _MaiaPickerState();
}

class _MaiaPickerState extends State<MaiaPicker> {
  int? _downloading;
  bool _error = false;

  Future<void> _choose(int level) async {
    setState(() {
      _downloading = level;
      _error = false;
    });
    final done = await widget.library.chooseLevel(level);
    if (!mounted) return;
    setState(() {
      _downloading = null;
      _error = !done;
    });
  }

  @override
  Widget build(BuildContext context) {
    final library = widget.library;
    final level = library.ratingLevel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Note(
          tr(
            'Nível da Maia, que escolhe o lance ensinado',
            'Maia level, which picks the move you are taught',
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final option in maiaLevels)
              ChoiceChip(
                label: Text('$option'),
                showCheckmark: false,
                selected: library.maiaLevel == option,
                onSelected: _downloading == null ? (_) => _choose(option) : null,
              ),
          ],
        ),
        if (_downloading != null)
          Note(tr('Baixando a rede $_downloading…', 'Downloading network $_downloading…')),
        if (_error) Note(_failed()),
        Note(
          [
            if (level != null) tr('Pelo seu rating: $level.', 'From your rating: $level.'),
            tr(
              'Vale para as próximas análises. Os outros níveis são baixados uma vez.',
              'Applies to new analyses. Other levels are downloaded once.',
            ),
          ].join(' '),
        ),
      ],
    );
  }
}
