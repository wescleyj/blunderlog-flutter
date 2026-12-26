/// Configurações: trocar de conta e atualizar o app.
library;

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/king_widget.dart';
import '../core/l10n.dart';
import '../core/library.dart';
import '../core/update.dart';
import 'king.dart';
import 'maia_dialog.dart';
import 'streak.dart';
import 'theme.dart';
import 'tutorial.dart';
import 'widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen(this.library, {super.key});
  final Library library;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _chessCom = TextEditingController(text: widget.library.username);
  late final _lichess = TextEditingController(text: widget.library.lichess);
  String _version = '';
  // Guardado como função: a resposta acompanha a troca de idioma.
  String Function()? _message;
  Release? _release;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) setState(() => _version = info.version);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _chessCom.dispose();
    _lichess.dispose();
    super.dispose();
  }

  Future<void> _change() async {
    if (widget.library.importing) return;
    FocusScope.of(context).unfocus();
    await widget.library.sync(_chessCom.text, _lichess.text);
    // A pessoa pode ter saído da tela enquanto as partidas chegavam.
    if (!mounted || widget.library.syncError.isNotEmpty) return;
    _chessCom.text = widget.library.username;
    _lichess.text = widget.library.lichess;
  }

  Future<void> _pin() async {
    if (await canInvite()) return pinKing();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          tr(
            'Se o rei ainda não está lá: segure a tela inicial, toque em Widgets e em Blunderlog.',
            "If the king isn't there yet: hold your home screen, tap Widgets, then Blunderlog.",
          ),
        ),
      ),
    );
  }

  Future<void> _replay() async {
    final streak = widget.library.streak;
    final goal = await showTutorial(context, streak);
    if (goal != null) await streak.setGoal(goal);
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _message = null;
      _release = null;
    });
    try {
      _release = await newerRelease(_version);
      if (_release == null) {
        _message = () => tr('Você já está na versão mais nova.', "You're on the latest version.");
      }
    } catch (_) {
      _message = () => tr(
        'Não consegui consultar o GitHub. Tente de novo.',
        "Couldn't check GitHub. Try again.",
      );
    }
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: ListenableBuilder(
        listenable: widget.library,
        builder: (context, _) => Text(tr('Configurações', 'Settings')),
      ),
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: widget.library,
        builder: (context, _) => ListView(
          padding: Gap.page,
          children: [
            Heading(tr('Suas contas', 'Your accounts')),
            AccountFields(chessCom: _chessCom, lichess: _lichess, onSubmitted: _change),
            FilledButton(
              onPressed: widget.library.importing ? null : _change,
              child: Text(tr('Salvar contas', 'Save accounts')),
            ),
            Note(
              tr(
                'Em branco desliga o site. As partidas continuam guardadas.',
                'Leave a field empty to turn that site off. Your games are kept.',
              ),
            ),
            SyncStatus(widget.library),
            Heading(tr('Aparência', 'Appearance')),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Alto contraste', 'High contrast')),
              subtitle: Text(
                tr(
                  'Fundo preto, letras mais claras e blocos contornados.',
                  'Black background, brighter text and outlined blocks.',
                ),
              ),
              value: widget.library.contrast,
              onChanged: widget.library.setContrast,
            ),
            // Nas duas línguas: quem caiu na errada acha do mesmo jeito.
            const Note('Language · Idioma'),
            LanguagePicker(widget.library),
            Heading(tr('Análise', 'Analysis')),
            Note(tr('Quantas partidas recentes analisar', 'How many recent games to analyse')),
            Wrap(
              spacing: 8,
              children: [
                for (final games in windowChoices)
                  ChoiceChip(
                    label: Text('$games'),
                    showCheckmark: false,
                    selected: widget.library.window == games,
                    onSelected: (_) => widget.library.setWindow(games),
                  ),
              ],
            ),
            if (widget.library.window > firstWindow)
              Note(
                tr(
                  'Com mais partidas a análise demora mais, o celular esquenta e o app pode '
                      'engasgar enquanto trabalha. Deixe na tomada.',
                  'More games take longer, warm up the phone and the app may stutter while it '
                      'works. Keep it plugged in.',
                ),
                color: context.colors.warn,
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Modo econômico', 'Battery saver')),
              subtitle: Text(tr('Esquenta menos e demora mais.', 'Runs cooler and takes longer.')),
              value: widget.library.economy,
              onChanged: widget.library.setEconomy,
            ),
            if (widget.library.nets != null) MaiaPicker(widget.library),
            Heading(tr('Meta do dia', 'Daily goal')),
            ListenableBuilder(
              listenable: widget.library.streak,
              builder: (context, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GoalChips(
                    value: widget.library.streak.goal,
                    onChanged: widget.library.streak.setGoal,
                  ),
                  Note(goalRule),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(tr('Pergunta do foco no widget', 'Focus question on the widget')),
                    subtitle: Text(
                      tr(
                        'Em verde, a pergunta do seu ponto fraco.',
                        'The question for your weak spot, in green.',
                      ),
                    ),
                    value: widget.library.streak.focus,
                    onChanged: widget.library.streak.setFocus,
                  ),
                ],
              ),
            ),
            const Heading('Widget'),
            Note(
              tr(
                'O rei na tela inicial mostra se o treino de hoje já foi feito.',
                "The king on your home screen shows whether today's practice is done.",
              ),
            ),
            FilledButton.tonal(
              onPressed: _pin,
              child: Text(tr('Adicionar à tela inicial', 'Add to home screen')),
            ),
            Heading(tr('Ajuda', 'Help')),
            FilledButton.tonal(
              onPressed: _replay,
              child: Text(tr('Rever o tutorial', 'Replay the tutorial')),
            ),
            Heading(tr('Atualização', 'Updates')),
            Note(
              _version.isEmpty
                  ? ''
                  : tr('Versão instalada: $_version', 'Installed version: $_version'),
            ),
            FilledButton.tonal(
              onPressed: _checking ? null : _check,
              child: Text(
                _checking
                    ? tr('Procurando…', 'Checking…')
                    : tr('Procurar atualização', 'Check for updates'),
              ),
            ),
            if (_message case final message?) Note(message()),
            if (_release != null) ...[
              Note(
                tr(
                  'Versão ${_release!.version} disponível.',
                  'Version ${_release!.version} is available.',
                ),
                color: context.colors.good,
              ),
              FilledButton(
                onPressed: () => openOutside(context, _release!.download),
                child: Text(tr('Baixar pelo navegador', 'Download in the browser')),
              ),
              Note(installHint),
            ],
            const SizedBox(height: 16),
            KingPeek(mood: _release != null ? Mood.content : Mood.curious),
          ],
        ),
      ),
    ),
  );
}
