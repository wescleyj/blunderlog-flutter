/// Configurações: trocar de conta e atualizar o app.
library;

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/king_widget.dart';
import '../core/library.dart';
import '../core/update.dart';
import 'king.dart';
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
  String _message = '';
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
      const SnackBar(
        content: Text(
          'Se o rei ainda não está lá: segure a tela inicial, toque em Widgets e em Blunderlog.',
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
      _message = '';
      _release = null;
    });
    try {
      _release = await newerRelease(_version);
      if (_release == null) _message = 'Você já está na versão mais nova.';
    } catch (_) {
      _message = 'Não consegui consultar o GitHub. Tente de novo.';
    }
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Configurações')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: widget.library,
        builder: (context, _) => ListView(
          padding: Gap.page,
          children: [
            const Heading('Suas contas'),
            AccountFields(chessCom: _chessCom, lichess: _lichess, onSubmitted: _change),
            FilledButton(
              onPressed: widget.library.importing ? null : _change,
              child: const Text('Salvar contas'),
            ),
            const Note('Em branco desliga o site. As partidas continuam guardadas.'),
            SyncStatus(widget.library),
            const Heading('Aparência'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Alto contraste'),
              subtitle: const Text('Fundo preto, letras mais claras e blocos contornados.'),
              value: widget.library.contrast,
              onChanged: widget.library.setContrast,
            ),
            const Heading('Análise'),
            const Note('Quantas partidas recentes analisar'),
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
                'Com mais partidas a análise demora mais, o celular esquenta e o app pode '
                'engasgar enquanto trabalha. Deixe na tomada.',
                color: context.colors.warn,
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Modo econômico'),
              subtitle: const Text('Esquenta menos e demora mais.'),
              value: widget.library.economy,
              onChanged: widget.library.setEconomy,
            ),
            const Heading('Meta do dia'),
            ListenableBuilder(
              listenable: widget.library.streak,
              builder: (context, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GoalChips(
                    value: widget.library.streak.goal,
                    onChanged: widget.library.streak.setGoal,
                  ),
                  const Note(goalRule),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Pergunta do foco no widget'),
                    subtitle: const Text('Em verde, a pergunta do seu ponto fraco.'),
                    value: widget.library.streak.focus,
                    onChanged: widget.library.streak.setFocus,
                  ),
                ],
              ),
            ),
            const Heading('Widget'),
            const Note('O rei na tela inicial mostra se o treino de hoje já foi feito.'),
            FilledButton.tonal(onPressed: _pin, child: const Text('Adicionar à tela inicial')),
            const Heading('Ajuda'),
            FilledButton.tonal(onPressed: _replay, child: const Text('Rever o tutorial')),
            const Heading('Atualização'),
            Note(_version.isEmpty ? '' : 'Versão instalada: $_version'),
            FilledButton.tonal(
              onPressed: _checking ? null : _check,
              child: Text(_checking ? 'Procurando…' : 'Procurar atualização'),
            ),
            if (_message.isNotEmpty) Note(_message),
            if (_release != null) ...[
              Note('Versão ${_release!.version} disponível.', color: context.colors.good),
              FilledButton(
                onPressed: () => openOutside(context, _release!.download),
                child: const Text('Baixar pelo navegador'),
              ),
              const Note(installHint),
            ],
            const SizedBox(height: 16),
            KingPeek(mood: _release != null ? Mood.content : Mood.curious),
          ],
        ),
      ),
    ),
  );
}
