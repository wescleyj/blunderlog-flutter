/// O tutorial da primeira entrada: o rei mostra o app e a pessoa toca de verdade. Os exemplos são
/// inventados, para funcionar antes de qualquer partida ser analisada.
library;

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart' show NormalMove, Side, Square;
import 'package:flutter/material.dart';

import '../core/board.dart';
import '../core/l10n.dart';
import '../core/lessons.dart';
import '../core/streak.dart' show Streak;
import 'king.dart';
import 'streak.dart';
import 'theme.dart';
import 'widgets.dart';

/// Abre o tutorial. Devolve a meta escolhida no fim, ou nulo para quem pulou.
Future<int?> showTutorial(BuildContext context, Streak streak) => Navigator.of(
  context,
).push<int>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => Tutorial(goal: streak.goal)));

const _steps = 5;
const _colors = ChessboardColorScheme.green;

class Tutorial extends StatefulWidget {
  const Tutorial({super.key, required this.goal});
  final int goal;

  @override
  State<Tutorial> createState() => _TutorialState();
}

class _TutorialState extends State<Tutorial> {
  int step = 0;
  bool done = false; // a pessoa já fez o que o passo pede
  late int goal = widget.goal;

  void _finishStep() => setState(() => done = true);

  void _go(int to) => setState(() {
    step = to;
    done = false;
  });

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: step == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _go(step - 1);
    },
    child: Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        // Encolhe quando a letra grande aperta o espaço dos pontinhos.
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Semantics(
            label: tr('Passo ${step + 1} de $_steps', 'Step ${step + 1} of $_steps'),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < _steps; i++)
                  Container(
                    width: i == step ? 20 : 8,
                    height: 8,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: i <= step ? brand : raised,
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          // Letra enorme não pode empurrar o botão de pular para fora da tela.
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(tr('Pular tutorial', 'Skip tutorial')),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: KeyedSubtree(
                key: ValueKey(step),
                child: switch (step) {
                  0 => _LessonStep(done: done, onDone: _finishStep),
                  1 => _TipStep(done: done, onDone: _finishStep),
                  2 => _BoardStep(done: done, onDone: _finishStep),
                  3 => _MenuStep(onDone: _finishStep),
                  _ => _GoalStep(goal: goal, onChanged: (g) => setState(() => goal = g)),
                },
              ),
            ),
            // O botão só aparece depois do toque; quem não quer brincar tem o "Pular".
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: step == _steps - 1
                  ? FilledButton(
                      onPressed: () => Navigator.pop(context, goal),
                      child: Text(tr('Começar', 'Start')),
                    )
                  : Visibility(
                      visible: done,
                      maintainSize: true,
                      maintainAnimation: true,
                      maintainState: true,
                      child: FilledButton(
                        onPressed: () => _go(step + 1),
                        child: Text(tr('Próximo', 'Next')),
                      ),
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// O rei e o que ele diz, no alto; embaixo, onde a pessoa mexe.
class _Page extends StatelessWidget {
  const _Page({required this.mood, required this.speech, required this.children});
  final Mood mood;
  final String speech;
  final List<Widget> children;

  @override
  // Só rola quando não cabe; cabendo, arrastar uma peça não disputa com a rolagem.
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // A troca de cara dá um pulinho, uma vez só.
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, animation) => ScaleTransition(
                scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
                child: child,
              ),
              child: KingFace(mood, key: ValueKey(mood), height: 80),
            ),
            const SizedBox(width: 8),
            Expanded(child: _Bubble(speech)),
          ],
        ),
        const SizedBox(height: 16),
        ...children,
      ],
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.speech);
  final String speech;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        color: raised,
        // O canto reto aponta para o rei.
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
          bottomRight: Radius.circular(16),
          bottomLeft: Radius.circular(2),
        ),
      ),
      child: Text(speech, style: const TextStyle(fontSize: 16, height: 1.3)),
    ),
  );
}

/// Uma lição de mentira, igual às de verdade: tocar abre, "Como evitar" conclui.
class _LessonStep extends StatelessWidget {
  const _LessonStep({required this.done, required this.onDone});
  final bool done;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final lesson = lessons['hung_piece']!;
    return _Page(
      mood: done ? Mood.content : Mood.curious,
      speech: done
          ? tr(
              'Isso! É por aqui que você aprende a não repetir.',
              "That's it! This is how you learn not to repeat them.",
            )
          : tr(
              'Oi! Eu guardo os erros que você mais repete. Toque neste e depois em "Como evitar".',
              'Hi! I keep the mistakes you repeat most. Tap this one, then "How to avoid it".',
            ),
      children: [
        Fold(
          title: lesson.title,
          aside: '4×',
          meter: 1,
          children: [
            Text(lesson.what),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: onDone,
              child: Text(tr('Como evitar', 'How to avoid it')),
            ),
          ],
        ),
        Note(tr('Exemplo. Os seus aparecem em Lições.', 'Example. Yours show up in Lessons.')),
      ],
    );
  }
}

/// Onde mora a dica: ela abre sozinha na lição, e o "i" a traz de volta.
class _TipStep extends StatefulWidget {
  const _TipStep({required this.done, required this.onDone});
  final bool done;
  final VoidCallback onDone;

  @override
  State<_TipStep> createState() => _TipStepState();
}

class _TipStepState extends State<_TipStep> {
  bool open = true;

  @override
  Widget build(BuildContext context) {
    final lesson = lessons['hung_piece']!;
    return _Page(
      mood: widget.done ? Mood.radiant : (open ? Mood.curious : Mood.surprised),
      speech: widget.done
          ? tr(
              'Achou! Sempre que esquecer, o "i" está aí.',
              'Found it! Whenever you forget, the "i" is there.',
            )
          : open
          ? tr(
              'A dica abre sozinha. Leu? Feche no X.',
              'The tip opens by itself. Read it? Close with X.',
            )
          : tr(
              'E para ver de novo? Toque no "i" verde lá em cima.',
              'Want to see it again? Tap the green "i" up there.',
            ),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 4, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        lesson.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Container(
                      // O aro só enquanto é a vez dele.
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: !open && !widget.done ? tipGreen : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: IconButton(
                        tooltip: tr('Dicas', 'Tips'),
                        icon: const Icon(Icons.info, color: tipGreen, size: 28),
                        onPressed: () {
                          if (open) return;
                          setState(() => open = true);
                          widget.onDone();
                        },
                      ),
                    ),
                  ],
                ),
                if (open) ...[
                  Row(
                    children: [
                      Expanded(child: Heading(tr('Faça assim', 'Do this'))),
                      IconButton(
                        tooltip: tr('Fechar a dica', 'Close the tip'),
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => open = false),
                      ),
                    ],
                  ),
                  Padding(padding: const EdgeInsets.only(right: 8), child: Text(lesson.todo[1])),
                ] else
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: Center(
                      child: _Still(fen: '3rk3/8/8/3Q4/8/8/8/4K3 b - - 0 1', from: 'd8', to: 'd5'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Tabuleiro parado com a seta do castigo.
class _Still extends StatelessWidget {
  const _Still({required this.fen, required this.from, required this.to});
  final String fen, from, to;

  @override
  Widget build(BuildContext context) => StaticChessboard(
    size: 180,
    orientation: Side.white,
    fen: fen,
    settings: const StaticChessboardSettings(colorScheme: _colors),
    shapes: {
      Arrow(color: bad.withValues(alpha: 0.85), orig: Square.parse(from)!, dest: Square.parse(to)!),
    },
  );
}

/// Um flashcard de um lance só: há uma torre de graça.
class _BoardStep extends StatefulWidget {
  const _BoardStep({required this.done, required this.onDone});
  final bool done;
  final VoidCallback onDone;

  @override
  State<_BoardStep> createState() => _BoardStepState();
}

class _BoardStepState extends State<_BoardStep> {
  final position = fromFen('4k3/8/8/3r4/8/8/3Q4/4K3 w - - 0 1');
  late final controller = ChessboardController(game: _data(true));
  int misses = 0;

  GameData _data(bool playable) => GameData(
    fen: position.fen,
    playerSide: playable ? PlayerSide.white : PlayerSide.none,
    sideToMove: Side.white,
    validMoves: {
      for (final from in position.board.bySide(Side.white).squares)
        from: position.legalMovesOf(from).squares.toSet(),
    },
  );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _play(NormalMove move) {
    if (move.uci == 'd2d5') {
      final after = position.playUnchecked(move);
      controller.updatePosition(
        GameData(
          fen: after.fen,
          playerSide: PlayerSide.none,
          sideToMove: after.turn,
          validMoves: const {},
        ),
        animate: false,
      );
      widget.onDone();
    } else {
      controller.updatePosition(_data(true), animate: false);
      setState(() => misses++);
    }
  }

  @override
  Widget build(BuildContext context) => _Page(
    mood: widget.done ? Mood.radiant : (misses > 0 ? Mood.suspicious : Mood.curious),
    speech: widget.done
        ? tr(
            'Boa! Nos Flashcards é assim, com posições das suas partidas.',
            "Nice! That's how Flashcards work, with positions from your games.",
          )
        : misses > 0
        ? tr(
            'Hum... a sua dama alcança a torre. Tente de novo.',
            'Hmm... your queen can reach the rook. Try again.',
          )
        : tr(
            'Agora jogue: você é as brancas. Tem uma peça de graça aí.',
            "Your turn: you're White. There's a free piece there.",
          ),
    children: [
      LayoutBuilder(
        builder: (context, box) {
          final height = MediaQuery.sizeOf(context).height;
          final size = [box.maxWidth, height * 0.42, 360.0].reduce((a, b) => a < b ? a : b);
          return Center(
            child: Chessboard(
              size: size,
              controller: controller,
              orientation: Side.white,
              settings: const ChessboardSettings(colorScheme: _colors, enableCoordinates: true),
              onMove: (played, {viaDragAndDrop}) => _play(played as NormalMove),
            ),
          );
        },
      ),
    ],
  );
}

List<(IconData, String, String)> get _tabs => [
  (
    Icons.home_outlined,
    tr('Lições', 'Lessons'),
    tr('o que você mais erra, o mais urgente primeiro.', 'what you miss most, most urgent first.'),
  ),
  (
    Icons.style_outlined,
    'Flashcards',
    tr('treine nas posições das suas partidas.', 'practice on positions from your games.'),
  ),
  (
    Icons.insights_outlined,
    tr('Padrões', 'Patterns'),
    tr('quando e onde você erra.', 'when and where you go wrong.'),
  ),
  (
    Icons.bolt_outlined,
    tr('Última', 'Latest'),
    tr('acabou de jogar? Veja aqui como foi.', 'just played? See how it went.'),
  ),
  (
    Icons.history,
    tr('Partidas', 'Games'),
    tr('todas, para abrir ou desconsiderar.', 'all of them, to open or ignore.'),
  ),
];

/// O menu de baixo, para experimentar sem sair do tutorial.
class _MenuStep extends StatefulWidget {
  const _MenuStep({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_MenuStep> createState() => _MenuStepState();
}

class _MenuStepState extends State<_MenuStep> {
  int? tab;

  @override
  Widget build(BuildContext context) => _Page(
    mood: tab == null ? Mood.curious : Mood.content,
    speech: tab == null
        ? tr('Este é o menu. Toque nos botões para conhecer.', 'This is the menu. Tap the buttons.')
        : '${_tabs[tab!].$2}: ${_tabs[tab!].$3}',
    children: [
      MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1,
        child: NavigationBar(
          selectedIndex: tab ?? 0,
          // Antes do primeiro toque nada fica marcado.
          indicatorColor: tab == null ? Colors.transparent : null,
          onDestinationSelected: (i) {
            setState(() => tab = i);
            widget.onDone();
          },
          destinations: [
            for (final t in _tabs) NavigationDestination(icon: Icon(t.$1), label: t.$2),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          const Icon(Icons.settings_outlined, color: muted),
          const SizedBox(width: 8),
          Expanded(
            child: Note(
              tr(
                'Lá no alto: conta, meta e este tutorial de novo.',
                'At the top: accounts, goal, language and this tutorial again.',
              ),
            ),
          ),
        ],
      ),
    ],
  );
}

class _GoalStep extends StatelessWidget {
  const _GoalStep({required this.goal, required this.onChanged});
  final int goal;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => _Page(
    mood: goal >= 10 ? Mood.radiant : Mood.content,
    speech: tr(
      'Por último: quantos erros você quer rever por dia?',
      'Last one: how many errors do you want to review each day?',
    ),
    children: [
      GoalChips(value: goal, onChanged: onChanged),
      Note(goalRule),
    ],
  );
}
