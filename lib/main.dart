import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'core/library.dart';
import 'core/phone_engine.dart';
import 'ui/flashcards.dart';
import 'ui/screens.dart';
import 'ui/settings.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final directory = await getApplicationSupportDirectory();
  final library = Library(
    directory,
    startEngine: startPhoneEngine,
    keepAwake: (on) => WakelockPlus.toggle(enable: on),
  );
  await library.load();
  runApp(BlunderlogApp(library));
}

class BlunderlogApp extends StatefulWidget {
  const BlunderlogApp(this.library, {super.key});
  final Library library;

  @override
  State<BlunderlogApp> createState() => _BlunderlogAppState();
}

class _BlunderlogAppState extends State<BlunderlogApp> with WidgetsBindingObserver {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Abrir (ou voltar ao) app depois de jogar já busca a partida nova.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _refresh() {
    final library = widget.library;
    if (library.username.isEmpty) return;
    final last = library.lastSync;
    if (last == null || DateTime.now().toUtc().difference(last).inMinutes >= 1) {
      library.sync();
    } else {
      library.analyse();
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Blunderlog',
    debugShowCheckedModeBanner: false,
    theme: theme(),
    home: ListenableBuilder(
      listenable: widget.library,
      builder: (context, _) {
        final library = widget.library;
        // Só sai da entrada quando uma conta trouxe dados.
        if (library.username.isEmpty) return Welcome(library);
        // O gesto de voltar, numa aba, leva às lições antes de fechar o app.
        return PopScope(
          canPop: tab == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) setState(() => tab = 0);
          },
          child: Scaffold(
            appBar: AppBar(
              title: Text(const ['Lições', 'Última partida', 'Flashcards', 'Partidas'][tab]),
              actions: [
                IconButton(
                  tooltip: 'Atualizar',
                  onPressed: library.importing ? null : library.sync,
                  icon: const Icon(Icons.refresh),
                ),
                Builder(
                  builder: (context) => IconButton(
                    tooltip: 'Configurações',
                    onPressed: () =>
                        Navigator.of(context)
                            .push(MaterialPageRoute<void>(builder: (_) => SettingsScreen(library))),
                    icon: const Icon(Icons.settings_outlined),
                  ),
                ),
              ],
            ),
            body: SafeArea(
              child: switch (tab) {
                0 => Home(library),
                1 => switch (library.games.firstOrNull) {
                  null => const Center(child: Text('Nenhuma partida ainda.')),
                  final last => GameBody(library, last.id, title: true, key: ValueKey(last.id)),
                },
                // Trocar de conta encerra o treino da conta anterior.
                2 => Flashcards(library, key: ValueKey(library.username)),
                _ => Games(library),
              },
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (i) => setState(() => tab = i),
              destinations: const [
                NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Lições'),
                NavigationDestination(icon: Icon(Icons.bolt_outlined), label: 'Última'),
                NavigationDestination(icon: Icon(Icons.style_outlined), label: 'Flashcards'),
                NavigationDestination(icon: Icon(Icons.history), label: 'Partidas'),
              ],
            ),
          ),
        );
      },
    ),
  );
}
