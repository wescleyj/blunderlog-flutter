/// Configurações: trocar de conta e atualizar o app.
library;

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/library.dart';
import '../core/update.dart';
import 'king.dart';
import 'theme.dart';
import 'widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen(this.library, {super.key});
  final Library library;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _name = TextEditingController();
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
    _name.dispose();
    super.dispose();
  }

  Future<void> _change() async {
    if (_name.text.trim().isEmpty || widget.library.importing) return;
    FocusScope.of(context).unfocus();
    await widget.library.sync(_name.text);
    // A pessoa pode ter saído da tela enquanto as partidas chegavam.
    if (mounted && widget.library.syncError.isEmpty) _name.clear();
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
          padding: const EdgeInsets.all(16),
          children: [
            const Heading('Conta do Chess.com'),
            Note('Agora: ${widget.library.username}'),
            const SizedBox(height: 8),
            TextField(
              controller: _name,
              maxLength: 25,
              autocorrect: false,
              enableSuggestions: false,
              onSubmitted: (_) => _change(),
              decoration: const InputDecoration(
                labelText: 'Outro usuário',
                border: OutlineInputBorder(),
              ),
            ),
            FilledButton(
              onPressed: widget.library.importing ? null : _change,
              child: const Text('Trocar de conta'),
            ),
            const Note('As partidas de cada conta ficam guardadas separadas.'),
            SyncStatus(widget.library),
            const Heading('Análise'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Modo econômico'),
              subtitle: const Text('Esquenta menos e demora mais.'),
              value: widget.library.economy,
              onChanged: widget.library.setEconomy,
            ),
            const Heading('Atualização'),
            Note(_version.isEmpty ? '' : 'Versão instalada: $_version'),
            FilledButton.tonal(
              onPressed: _checking ? null : _check,
              child: Text(_checking ? 'Procurando…' : 'Procurar atualização'),
            ),
            if (_message.isNotEmpty) Note(_message),
            if (_release != null) ...[
              Note('Versão ${_release!.version} disponível.', color: good),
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
