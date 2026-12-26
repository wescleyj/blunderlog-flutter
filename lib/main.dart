import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'core/king_widget.dart';
import 'core/insights.dart';
import 'core/l10n.dart';
import 'core/lessons.dart';
import 'core/library.dart';
import 'core/maia_levels.dart';
import 'core/phone_engine.dart';
import 'core/update.dart';
import 'ui/flashcards.dart';
import 'ui/king.dart';
import 'ui/maia_dialog.dart';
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
    nets: MaiaNets(
      Directory('${directory.path}/maia'),
      bundled: () async {
        final net = await rootBundle.load('assets/maia-1100.pb.gz');
        return net.buffer.asUint8List(net.offsetInBytes, net.lengthInBytes);
      },
    ),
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
  bool _english = english;

  /// Atualiza a pergunta do ponto fraco e, na primeira vez, abre o tutorial.
  Future<void> _changed() async {
    final library = widget.library;
    if (!mounted) return;
    if (library.contrast != _contrast) setState(() => _contrast = library.contrast);
    if (english != _english) _translate();
    if (!library.linked) return;
    _offerLevel();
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

  bool _offering = false;

  /// Chegou a um nível novo: pergunta se quer a rede Maia dele.
  Future<void> _offerLevel() async {
    final library = widget.library;
    final level = library.levelToOffer;
    if (level == null || _offering) return;
    _offering = true;
    try {
      await null; // deixa _changed abrir o tutorial antes
      await _welcome; // não passa por cima do tutorial
      final context = navigator.currentState?.overlay?.context;
      if (context == null || !context.mounted || library.levelToOffer != level) return;
      await offerLevel(context, library, level);
    } finally {
      _offering = false;
    }
  }

  /// Troca de idioma: refaz todas as telas abertas, inclusive o que é `const`, sem perder onde
  /// a pessoa está. A pergunta e os textos do widget saem de novo.
  void _translate() {
    _english = english;
    _insights = null;
    void rebuild(Element element) {
      element.markNeedsBuild();
      element.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
    setState(() {}); // o MaterialApp troca os textos do próprio Flutter
    publishKing(widget.library.streak);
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          tr(
            'Meta: ${streak.goal} por dia. Mude em Configurações.',
            'Goal: ${streak.goal} a day. Change it in Settings.',
          ),
        ),
      ),
    );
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
    // Sem isto, o menu de colar e o "voltar" saem em inglês com o app em português.
    locale: Locale(tr('pt', 'en')),
    supportedLocales: const [Locale('pt'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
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
                [
                  tr('Lições', 'Lessons'),
                  'Flashcards',
                  tr('Padrões', 'Patterns'),
                  tr('Última partida', 'Latest game'),
                  tr('Partidas', 'Games'),
                ][tab],
              ),
              actions: [
                IconButton(
                  tooltip: tr('Atualizar', 'Refresh'),
                  onPressed: library.importing ? null : library.sync,
                  icon: const Icon(Icons.refresh),
                ),
                Builder(
                  builder: (context) => IconButton(
                    tooltip: tr('Configurações', 'Settings'),
                    onPressed: () => Navigator.of(context).push(route(SettingsScreen(library))),
                    icon: const Icon(Icons.settings_outlined),
                  ),
                ),
              ],
            ),
            body: SafeArea(
              child: switch (tab) {
                0 => Home(library),
                // Trocar de conta (ou de idioma) encerra o treino que estava aberto.
                1 => Flashcards(library, key: ValueKey('${library.profile}|$english')),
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
                        Text(tr('Nenhuma partida ainda.', 'No games yet.')),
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
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.home_outlined),
                    label: tr('Lições', 'Lessons'),
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.style_outlined),
                    label: 'Flashcards',
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.insights_outlined),
                    label: tr('Padrões', 'Patterns'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.bolt_outlined),
                    label: tr('Última', 'Latest'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.history),
                    label: tr('Partidas', 'Games'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
