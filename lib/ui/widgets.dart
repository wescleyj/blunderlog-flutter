/// Peças de tela usadas em mais de um lugar.
library;

import 'dart:math' as math;

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart' show Side, Square;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/insights.dart' as core;
import '../core/l10n.dart';
import '../core/library.dart';
import '../core/models.dart';
import 'theme.dart';

Map<String, String> get resultLabel => {
  'win': tr('Vitória', 'Win'),
  'loss': tr('Derrota', 'Loss'),
  'draw': tr('Empate', 'Draw'),
};

const _monthNames = [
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

String when(DateTime value) {
  final d = value.toLocal();
  String two(int n) => '$n'.padLeft(2, '0');
  // Em inglês o mês vai por extenso: 03/04 quer dizer coisas diferentes em cada país.
  final day = tr('${two(d.day)}/${two(d.month)}', '${_monthNames[d.month - 1]} ${d.day}');
  return '$day ${two(d.hour)}:${two(d.minute)}';
}

/// Abre no navegador. Um aparelho sem navegador, ou que recuse, recebe um aviso.
Future<void> openOutside(BuildContext context, Uri address) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  var opened = false;
  try {
    opened = await launchUrl(address, mode: LaunchMode.externalApplication);
  } catch (_) {
    // Cai no aviso abaixo.
  }
  if (!opened) {
    messenger?.showSnackBar(
      SnackBar(content: Text(tr('Não consegui abrir o navegador.', "Couldn't open the browser."))),
    );
  }
}

class Heading extends StatelessWidget {
  const Heading(this.value, {super.key});
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Gap.xl, bottom: Gap.s),
    child: Text(value, style: Theme.of(context).textTheme.titleMedium),
  );
}

class Note extends StatelessWidget {
  const Note(this.value, {super.key, this.color});
  final String value;

  /// Sem cor, é o cinza de apoio do tema.
  final Color? color;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Gap.xs),
    child: Text(value, style: TextStyle(color: color ?? context.colors.muted)),
  );
}

/// Bloco que abre ao toque: o título resume, o resto espera.
class Fold extends StatelessWidget {
  const Fold({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.aside,
    this.meter,
    this.alert = false,
  });

  final String title;
  final String? subtitle, aside;
  final double? meter; // 0 a 1, para comparar de relance
  final bool alert;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ExpansionTile(
      shape: const Border(),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (subtitle != null)
            Text(subtitle!, style: TextStyle(color: context.colors.muted, fontSize: 13)),
          Row(
            children: [
              Expanded(
                child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              // Com a letra grande, o resumo quebra a linha em vez de vazar da tela.
              if (aside != null)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: Text(
                    aside!,
                    style: TextStyle(
                      color: alert ? context.colors.bad : context.colors.muted,
                      fontSize: 13,
                    ),
                  ),
                ),
            ],
          ),
          if (meter != null)
            Padding(
              padding: const EdgeInsets.only(top: Gap.s),
              child: LinearProgressIndicator(value: meter),
            ),
        ],
      ),
      childrenPadding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.l),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

/// Uma marca por vez que a posição apareceu; as vermelhas são as que deram errado.
class Tally extends StatelessWidget {
  const Tally({super.key, required this.errors, required this.reached});
  final int errors, reached;

  @override
  Widget build(BuildContext context) {
    final total = reached.clamp(1, 12);
    final wrong = (errors / reached * total).round().clamp(1, total);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.s),
      // Wrap: com a letra grande, as marcas descem em vez de vazar da tela.
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        runSpacing: 4,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text.rich(
              TextSpan(
                text: tr('Errou ', 'Missed '),
                children: [
                  TextSpan(
                    text: tr('$errors de $reached', '$errors of $reached'),
                    style: TextStyle(
                      color: context.colors.bad,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          for (var i = 0; i < total; i++)
            Container(
              width: 16,
              height: 10,
              decoration: BoxDecoration(
                color: i < wrong ? context.colors.bad : context.colors.raised,
                borderRadius: BorderRadius.circular(Corner.tiny),
              ),
            ),
        ],
      ),
    );
  }
}

class ColorTabs extends StatelessWidget {
  const ColorTabs({super.key, required this.value, required this.onChanged});
  final String value; // '' | white | black
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => SegmentedButton<String>(
    showSelectedIcon: false,
    segments: [
      ButtonSegment(value: '', label: Text(tr('Todas', 'All'))),
      ButtonSegment(value: 'white', label: Text(tr('Brancas', 'White'))),
      ButtonSegment(value: 'black', label: Text(tr('Pretas', 'Black'))),
    ],
    selected: {value},
    onSelectionChanged: (s) => onChanged(s.first),
  );
}

Map<String, String> get phaseNames => {
  'opening': tr('Abertura', 'Opening'),
  'middlegame': tr('Meio-jogo', 'Middlegame'),
  'endgame': tr('Final', 'Endgame'),
};

/// Em que parte da partida. Quebra em duas linhas com a letra grande.
class PhaseChips extends StatelessWidget {
  const PhaseChips({super.key, required this.value, required this.onChanged});
  final String value; // '' ou uma chave de phaseNames
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 4,
    children: [
      for (final entry in {'': tr('Tudo', 'Any'), ...phaseNames}.entries)
        ChoiceChip(
          label: Text(entry.value),
          showCheckmark: false,
          // "Middlegame" é comprido: sem a folga, os quatro cabem numa linha só.
          labelPadding: EdgeInsets.symmetric(horizontal: english ? 0 : 2),
          selected: value == entry.key,
          onSelected: (_) => onChanged(entry.key),
        ),
    ],
  );
}

class Badge2 extends StatelessWidget {
  const Badge2(this.count, this.color, this.label, {super.key});
  final int count;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$count $label',
    excludeSemantics: true,
    child: Container(
      constraints: const BoxConstraints(minWidth: 28),
      height: 28,
      margin: const EdgeInsets.only(left: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(Corner.mark)),
      child: Text(
        '$count',
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: color == context.colors.raised ? context.colors.text : context.colors.onBrand,
        ),
      ),
    ),
  );
}

class GameRow extends StatelessWidget {
  const GameRow(
    this.game, {
    super.key,
    required this.onTap,
    this.running = false,
    this.queued = true,
    this.showSite = false,
    this.onIgnore,
  });
  final Game game;
  final VoidCallback onTap;
  final bool running, queued;

  /// Com as duas contas ligadas, cada linha diz de onde veio a partida.
  final bool showSite;

  /// Desconsiderar (ou voltar a considerar) sem abrir a partida.
  final VoidCallback? onIgnore;

  Widget _errors(Palette c) {
    if (game.ignored) {
      return Text(tr('Desconsiderada', 'Ignored'), style: TextStyle(color: c.muted, fontSize: 13));
    }
    if (game.status != GameStatus.done) {
      final label = switch (game.status) {
        GameStatus.skipped => tr('Curta demais', 'Too short'),
        GameStatus.failed => tr('Falhou', 'Failed'),
        _ =>
          running
              ? tr('Analisando…', 'Analysing…')
              : queued
              ? tr('Na fila', 'Queued')
              : tr('Não analisada', 'Not analysed'),
      };
      return Text(label, style: TextStyle(color: c.muted, fontSize: 13));
    }
    final blunders = game.count('blunder'), mistakes = game.count('mistake');
    final slips = game.count('inaccuracy');
    if (blunders + mistakes + slips == 0) {
      return Text(tr('Sem erros', 'No errors'), style: TextStyle(color: c.good, fontSize: 13));
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (blunders > 0) Badge2(blunders, c.bad, tr('erros graves', 'blunders')),
        if (mistakes > 0) Badge2(mistakes, c.warn, tr('erros', 'mistakes')),
        if (slips > 0) Badge2(slips, c.raised, tr('imprecisões', 'inaccuracies')),
      ],
    );
  }

  /// Sem limite, a letra grande fazia o lado direito engolir a linha inteira.
  Widget _limited(Palette c, double width) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: width),
    child: FittedBox(fit: BoxFit.scaleDown, child: _errors(c)),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: EdgeInsets.only(left: 16, right: onIgnore == null ? 16 : 4),
        horizontalTitleGap: 8,
        leading: SizedBox(
          width: 58,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              resultLabel[game.result]!,
              style: TextStyle(
                color: switch (game.result) {
                  'win' => c.good,
                  'loss' => c.bad,
                  _ => c.muted,
                },
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        title: Text(game.opponent, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Row(
          children: [
            Semantics(
              label: game.color == 'white'
                  ? tr('de brancas', 'as White')
                  : tr('de pretas', 'as Black'),
              child: Container(
                width: 11,
                height: 11,
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: game.color == 'white' ? Colors.white : Colors.black,
                  border: Border.all(color: c.muted),
                  borderRadius: BorderRadius.circular(Corner.tiny),
                ),
              ),
            ),
            Flexible(
              child: Text(
                // O site vai na linha de baixo: ao lado da data ele era cortado em tela estreita.
                showSite ? '${when(game.playedAt)}\n${game.site}' : when(game.playedAt),
                // Com a letra grande a hora desce, em vez de sumir.
                maxLines: showSite ? 3 : 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: c.muted),
              ),
            ),
          ],
        ),
        trailing: onIgnore == null
            ? _limited(c, 110)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _limited(c, 96),
                  // Afastado das contagens, para não ser tocado sem querer.
                  const SizedBox(width: Gap.s),
                  IconButton(
                    tooltip: game.ignored
                        ? tr('Voltar a considerar', 'Count it again')
                        : tr('Desconsiderar esta partida', 'Ignore this game'),
                    icon: Icon(game.ignored ? Icons.undo : Icons.block, size: 20, color: c.muted),
                    onPressed: onIgnore,
                  ),
                ],
              ),
      ),
    );
  }
}

/// Um erro contado em passos, um tabuleiro por passo, com setas para avançar.
class Walkthrough extends StatefulWidget {
  const Walkthrough({super.key, required this.game, required this.move});
  final Game game;
  final Move move;

  @override
  State<Walkthrough> createState() => _WalkthroughState();
}

class _WalkthroughState extends State<Walkthrough> {
  int index = 1; // começa no seu lance

  @override
  void didUpdateWidget(Walkthrough old) {
    super.didUpdateWidget(old);
    if (old.move.fen != widget.move.fen || old.move.uci != widget.move.uci) {
      index = 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final steps = core.steps(widget.move); // na hora, para sair no idioma atual
    final step = steps[index];
    final names = {
      'before': tr('Antes', 'Before'),
      'played': tr('Seu lance', 'Your move'),
      'punished': tr('Castigo', 'Punishment'),
      'better': tr('Melhor', 'Best'),
    };
    final label = names[step.key]!;
    final game = widget.game;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: '$label. ${step.text}',
          child: LayoutBuilder(
            builder: (context, box) => Center(
              child: StaticChessboard(
                // Deitado, o tabuleiro encolhe para os botões continuarem à vista.
                size: math.min(
                  box.maxWidth.clamp(0, 440),
                  math.max(160, MediaQuery.sizeOf(context).height - 190),
                ),
                orientation: game.color == 'white' ? Side.white : Side.black,
                fen: step.fen,
                settings: const StaticChessboardSettings(
                  colorScheme: ChessboardColorScheme.green,
                  enableCoordinates: true,
                ),
                shapes: {
                  if (step.from != null)
                    Arrow(
                      color: (step.key == 'better' ? arrowGood : bad).withValues(alpha: 0.85),
                      orig: Square.parse(step.from!)!,
                      dest: Square.parse(step.to!)!,
                    ),
                },
              ),
            ),
          ),
        ),
        // Um botão por situação: dá para ir direto a qualquer uma.
        Padding(
          padding: const EdgeInsets.symmetric(vertical: Gap.xs),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: Gap.xs,
            children: [
              for (var i = 0; i < steps.length; i++)
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                  label: Text(names[steps[i].key]!),
                  labelStyle: TextStyle(
                    color: steps[i].key == 'better'
                        ? context.colors.good
                        : (steps[i].key == 'before' ? context.colors.text : context.colors.bad),
                    fontWeight: FontWeight.w700,
                  ),
                  showCheckmark: false,
                  selected: i == index,
                  onSelected: (_) => setState(() => index = i),
                ),
            ],
          ),
        ),
        Text(step.text, textAlign: TextAlign.center),
        if (step.line.isNotEmpty)
          Text(
            step.line,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.colors.muted),
          ),
        const SizedBox(height: Gap.s),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                tr(
                  'Lance ${widget.move.moveNumber} contra ${game.opponent}',
                  'Move ${widget.move.moveNumber} against ${game.opponent}',
                ),
                style: TextStyle(color: context.colors.muted, fontSize: 13),
              ),
            ),
            if (game.url.isNotEmpty)
              IconButton(
                tooltip: tr('Abrir a partida no ${game.site}', 'Open the game on ${game.site}'),
                iconSize: 18,
                icon: const Icon(Icons.open_in_new),
                onPressed: () => openOutside(context, Uri.parse(game.url)),
              ),
          ],
        ),
      ],
    );
  }
}

/// Andamento da busca e da análise, e o que deu errado.
class SyncStatus extends StatelessWidget {
  const SyncStatus(this.library, {super.key});
  final Library library;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final message in [library.syncError, library.engineError])
        if (message.isNotEmpty) Note(message, color: context.colors.bad),
      if (library.importing) Note(tr('Buscando partidas…', 'Fetching games…')),
      if (library.analysing && library.waiting > 0) ...[
        Note(
          tr(
            '${library.waiting} na fila. Deixe o app aberto.',
            '${library.waiting} queued. Keep the app open.',
          ),
        ),
        LinearProgressIndicator(
          value: 1 - library.waiting / library.scopeSize.clamp(library.waiting, 1 << 30),
        ),
        Note(_move()),
      ] else if (library.analysing && library.deepening) ...[
        Note(
          tr(
            'Revisando a fundo as últimas partidas. Deixe o app aberto.',
            'Taking a deeper look at your latest games. Keep the app open.',
          ),
        ),
        const LinearProgressIndicator(),
        Note(_move()),
      ] else if (library.finished && !library.analysing && !library.importing)
        Note(tr('Análise concluída. O motor está desligado.', 'Analysis done. The engine is off.')),
    ],
  );

  String _move() => tr(
    'Lance ${library.currentMove} da partida atual',
    'Move ${library.currentMove} of the current game',
  );
}

/// A escolha do idioma, cada um com a sua bandeira e escrito nele mesmo: quem não lê o idioma
/// atual ainda acha o seu.
class LanguagePicker extends StatelessWidget {
  const LanguagePicker(this.library, {super.key});
  final Library library;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    children: [
      for (final (on, label) in const [(true, '🇺🇸 English'), (false, '🇧🇷 Português')])
        ChoiceChip(
          label: Text(label),
          showCheckmark: false,
          selected: english == on,
          onSelected: (_) => library.setEnglish(on),
        ),
    ],
  );
}

/// Um campo para cada site; quem usa só um deixa o outro em branco.
class AccountFields extends StatelessWidget {
  const AccountFields({
    super.key,
    required this.chessCom,
    required this.lichess,
    required this.onSubmitted,
  });
  final TextEditingController chessCom, lichess;
  final VoidCallback onSubmitted;

  Widget _field(TextEditingController controller, String label, int max, TextInputAction action) =>
      TextField(
        controller: controller,
        maxLength: max,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: action,
        onSubmitted: action == TextInputAction.go ? (_) => onSubmitted() : null,
        decoration: InputDecoration(labelText: label),
      );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _field(chessCom, tr('Usuário no Chess.com', 'Chess.com username'), 25, TextInputAction.next),
      _field(lichess, tr('Usuário no Lichess', 'Lichess username'), 30, TextInputAction.go),
    ],
  );
}

/// Toda tela empilhada tem os próprios avisos: um aviso que "voa" entre duas
/// telas quebra quando a pessoa volta no meio da animação.
Route<void> route(Widget screen) =>
    MaterialPageRoute<void>(builder: (_) => ScaffoldMessenger(child: screen));
