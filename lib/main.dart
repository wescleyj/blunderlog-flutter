import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'core/king_widget.dart';
import 'core/insights.dart';
import 'core/lessons.dart';
import 'core/library.dart';
import 'core/maia.dart';
import 'core/phone_engine.dart';
import 'core/update.dart';
import 'ui/flashcards.dart';
import 'ui/king.dart';
import 'ui/patterns.dart';
import 'ui/screens.dart';
import 'ui/settings.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';
import 'ui/tutorial.dart';
import 'ui/update_dialog.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final directory = await getApplicationSupportDirectory();
  final library = Library(
    directory,
    human: lazyMaia(() async {
      final net = await rootBundle.load('assets/maia-1100.pb.gz');
      return net.buffer.asUint8List(net.offsetInBytes, net.lengthInBytes);
    }),
    startEngine: startPhoneEngine,
    keepAwake: (on) => WakelockPlus.toggle(enable: on),
  );
  await library.load();
  final skipped = File('${directory.path}/versao_adiada');
  final seen = File('${directory.path}/tutorial_visto');
  runApp(BlunderlogApp(library, update: (skipped: skipped, find: null), tutorial: seen));
}

class BlunderlogApp extends StatefulWidget {
  const BlunderlogApp(this.library, {super.key, this.update, this.tutorial});

  /// Marca de que o tutorial já foi mostrado; sem ela (nos testes de tela) ele não abre.
  final File? tutorial;
  final Library library;

  /// Onde procurar versão nova ao abrir; nos testes fica nulo e nada vai à rede.
  final ({File skipped, Future<Release?> Function()? find})? update;

  @override
  State<BlunderlogApp> createState() => _BlunderlogAppState();
}

class _BlunderlogAppState extends State<BlunderlogApp> with WidgetsBindingObserver {
  int tab = 0;
  final navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    _checkUpdate();
    widget.library.streak.addListener(_trained);
    widget.library.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) => _changed());
    kingChannel.setMethodCallHandler((call) async {
      if (call.method == 'open') _train();
    });
    _publish();
  }

  /// Toque no widget: direto para os flashcards.
  void _train() {
    navigator.currentState?.popUntil((route) => route.isFirst);
    setState(() => tab = 1);
  }

  Future<void> _publish() async {
    if (await openedFromKing() && mounted) _train();
    await publishKing(widget.library.streak);
  }

  void _trained() => publishKing(widget.library.streak);

  Insights? _insights;

  /// O tutorial em andamento, se já foi aberto nesta execução.
  Future<void>? _welcome;

  // A análise avisa a cada lance: o app inteiro só é refeito quando o tema muda.
  late bool _contrast = widget.library.contrast;

  /// Atualiza a pergunta do ponto fraco e, na primeira vez, abre o tutorial.
  Future<void> _changed() async {
    final library = widget.library;
    if (!mounted) return;
    if (library.contrast != _contrast) setState(() => _contrast = library.contrast);
    if (!library.linked) return;
    if (!identical(_insights, library.insights)) {
      _insights = library.insights;
      final top = _insights!.ranking().firstOrNull;
      library.streak.setQuestion(top == null ? '' : lessons[top.kind]!.question);
    }
    final context = navigator.currentState?.overlay?.context;
    final seen = widget.tutorial;
    if (seen == null || _welcome != null || context == null) return;
    if (seen.existsSync()) {
      _welcome = Future.value(); // não perguntar ao disco a cada aviso
      return;
    }
    _welcome = _tutorial(context, seen);
  }

  Future<void> _tutorial(BuildContext context, File seen) async {
    final streak = widget.library.streak;
    final goal = await showTutorial(context, streak);
    try {
      seen.createSync();
    } on FileSystemException {
      // Sem gravar, ele só aparece de novo na próxima abertura.
    }
    if (goal != null) return streak.setGoal(goal);
    if (streak.goalChosen || !context.mounted) return;
    // Quem pulou fica com a meta padrão, sem outra pergunta.
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Meta: ${streak.goal} por dia. Mude em Configurações.')));
    await streak.setGoal(streak.goal);
  }

  Future<void> _checkUpdate() async {
    final update = widget.update;
    if (update == null) return;
    final release = await pendingUpdate(update.skipped, update.find);
    final context = navigator.currentState?.overlay?.context;
    await _welcome; // o aviso não passa por cima do tutorial
    if (release == null || context == null || !context.mounted) return;
    await offerUpdate(context, release, update.skipped);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.library.streak.removeListener(_trained);
    widget.library.removeListener(_changed);
    super.dispose();
  }

  // Abrir (ou voltar ao) app depois de jogar já busca a partida nova.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _refresh();
    publishKing(widget.library.streak); // o dia pode ter virado
  }

  void _refresh() {
    final library = widget.library;
    if (!library.linked) return;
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
    navigatorKey: navigator,
    debugShowCheckedModeBanner: false,
    theme: _contrast ? contrastTheme : normalTheme,
    home: ListenableBuilder(
      listenable: widget.library,
      builder: (context, _) {
        final library = widget.library;
        // Só sai da entrada quando uma conta trouxe dados.
        if (!library.linked) return Welcome(library);
        // O gesto de voltar, numa aba, leva às lições antes de fechar o app.
        return PopScope(
          canPop: tab == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) setState(() => tab = 0);
          },
          child: Scaffold(
            appBar: AppBar(
              title: Text(
                const ['Lições', 'Flashcards', 'Padrões', 'Última partida', 'Partidas'][tab],
              ),
              actions: [
                IconButton(
                  tooltip: 'Atualizar',
                  onPressed: library.importing ? null : library.sync,
                  icon: const Icon(Icons.refresh),
                ),
                Builder(
                  builder: (context) => IconButton(
                    tooltip: 'Configurações',
                    onPressed: () => Navigator.of(context).push(route(SettingsScreen(library))),
                    icon: const Icon(Icons.settings_outlined),
                  ),
                ),
              ],
            ),
            body: SafeArea(
              child: switch (tab) {
                0 => Home(library),
                // Trocar de conta encerra o treino da conta anterior.
                1 => Flashcards(library, key: ValueKey(library.profile)),
                2 => Patterns(library),
                3 => switch (library.games.firstOrNull) {
                  null => Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        KingFace(
                          library.syncError.isEmpty ? Mood.waiting : Mood.impatient,
                          height: 96,
                        ),
                        const Text('Nenhuma partida ainda.'),
                      ],
                    ),
                  ),
                  final last => GameBody(library, last.id, title: true, key: ValueKey(last.id)),
                },
                _ => Games(library),
              },
            ),
            bottomNavigationBar: MediaQuery.withClampedTextScaling(
              // Acima disso 'Flashcards' quebra em duas linhas num celular estreito.
              maxScaleFactor: 1.05,
              child: NavigationBar(
                selectedIndex: tab,
                onDestinationSelected: (i) => setState(() => tab = i),
                destinations: const [
                  NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Lições'),
                  NavigationDestination(icon: Icon(Icons.style_outlined), label: 'Flashcards'),
                  NavigationDestination(icon: Icon(Icons.insights_outlined), label: 'Padrões'),
                  NavigationDestination(icon: Icon(Icons.bolt_outlined), label: 'Última'),
                  NavigationDestination(icon: Icon(Icons.history), label: 'Partidas'),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
