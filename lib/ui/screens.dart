/// As telas: início (usuário), lições, lição de um tipo, partidas e uma partida.
library;

import 'package:flutter/material.dart';

import '../core/insights.dart';
import '../core/l10n.dart';
import '../core/lessons.dart';
import '../core/library.dart';
import '../core/models.dart';
import '../core/openings.dart';
import '../core/swings.dart';
import 'flashcards.dart';
import 'game_chart.dart';
import 'king.dart';
import 'settings.dart';
import 'streak.dart';
import 'theme.dart';
import 'widgets.dart';

void _open(BuildContext context, Widget screen) => Navigator.of(context).push(route(screen));

/// Primeira abertura: cada pessoa digita o próprio usuário.
class Welcome extends StatefulWidget {
  const Welcome(this.library, {super.key});
  final Library library;

  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  final _chessCom = TextEditingController(), _lichess = TextEditingController();

  @override
  void dispose() {
    _chessCom.dispose();
    _lichess.dispose();
    super.dispose();
  }

  void _start() {
    if (widget.library.importing) return;
    if (_chessCom.text.trim().isEmpty && _lichess.text.trim().isEmpty) return;
    widget.library.sync(_chessCom.text, _lichess.text);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Gap.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Primeira pergunta: em que idioma.
                LanguagePicker(widget.library),
                const SizedBox(height: Gap.l),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: KingFace(Mood.content, height: 88),
                ),
                const Text(
                  'Blunderlog',
                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
                ),
                Note(
                  tr(
                    'Descubra os erros que você mais repete. Suas partidas são analisadas '
                        'aqui no celular.',
                    'Find the mistakes you repeat the most. Your games are analysed right here '
                        'on your phone.',
                  ),
                ),
                const SizedBox(height: 16),
                Note(tr('Preencha um dos dois, ou os dois.', 'Fill in one of them, or both.')),
                const SizedBox(height: 8),
                AccountFields(chessCom: _chessCom, lichess: _lichess, onSubmitted: _start),
                FilledButton(
                  onPressed: widget.library.importing ? null : _start,
                  child: Text(tr('Importar partidas', 'Import games')),
                ),
                SyncStatus(widget.library),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class Home extends StatefulWidget {
  const Home(this.library, {super.key});
  final Library library;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  String color = '', phase = '';

  @override
  Widget build(BuildContext context) {
    final library = widget.library;
    final insights = library.insights;
    final repeated = insights.repeated(color: color, phase: phase);
    final ranking = insights.ranking(color: color, phase: phase);
    final overcome = insights.repeated(color: color, phase: phase, overcome: true);
    final most = ranking.fold(1, (m, r) => r.recent > m ? r.recent : m);
    final relapses = repeated.where((r) => r.state.relapse).length;
    return KingBackdrop(
      eyes: 40,
      // Sem partida analisada ainda, ele espera junto.
      mood: library.analysed == 0 ? Mood.waiting : Mood.curious,
      child: ListView(
        padding: Gap.page,
        children: [
          ColorTabs(value: color, onChanged: (c) => setState(() => color = c)),
          PhaseChips(value: phase, onChanged: (p) => setState(() => phase = p)),
          SyncStatus(library),
          if (phase.isNotEmpty && ranking.isNotEmpty)
            FilledButton(
              onPressed: () => _open(context, TrainScreen(library, '', color, phase: phase)),
              child: Text(
                tr(
                  'Treinar ${phaseNames[phase]!.toLowerCase()}',
                  'Practice the ${phaseNames[phase]!.toLowerCase()}',
                ),
              ),
            ),
          if (ranking.isEmpty)
            Note(
              library.analysed == 0
                  ? tr(
                      'As lições aparecem aqui conforme as partidas forem analisadas.',
                      'Lessons show up here as your games are analysed.',
                    )
                  : phase.isEmpty
                  ? tr(
                      'Nenhum ponto fraco nas últimas partidas.',
                      'No weak spot in your latest games.',
                    )
                  : tr(
                      'Nenhum ponto fraco nessa parte da partida.',
                      'No weak spot in this part of the game.',
                    ),
            ),
          if (ranking.isNotEmpty)
            Heading(
              tr(
                'Pontos fracos (últimas ${library.window} partidas)',
                'Weak spots (last ${library.window} games)',
              ),
            ),
          if (ranking.isNotEmpty) Note(tr('o mais urgente primeiro', 'most urgent first')),
          for (final row in ranking)
            Fold(
              key: ValueKey(row.kind),
              title: lessons[row.kind]!.title,
              aside: row.relapse ? tr('Retrocedeu', 'Relapsed') : '${row.recent}×',
              meter: row.recent / most,
              alert: row.relapse,
              children: [
                Text(lessons[row.kind]!.what),
                if (row.trend == 'down')
                  Note(tr('Diminuindo', 'Going down'), color: context.colors.good),
                if (row.trend == 'up')
                  Note(tr('Aumentando', 'Going up'), color: context.colors.bad),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () =>
                      _open(context, TrainScreen(library, row.kind, color, phase: phase)),
                  child: Text(tr('Treinar', 'Practice')),
                ),
                const SizedBox(height: 8),
                FilledButton.tonal(
                  onPressed: () =>
                      _open(context, LessonScreen(library, row.kind, color, phase: phase)),
                  child: Text(tr('Como evitar', 'How to avoid it')),
                ),
              ],
            ),
          if (repeated.isNotEmpty || overcome.isNotEmpty)
            Heading(tr('Revisar também', 'Also review')),
          if (repeated.isNotEmpty)
            Fold(
              title: tr('Posições repetidas', 'Repeated positions'),
              aside: relapses > 0
                  ? tr(
                      '$relapses ${relapses == 1 ? 'retrocedeu' : 'retrocederam'}',
                      '$relapses relapsed',
                    )
                  : '${repeated.length}',
              alert: relapses > 0,
              children: [for (final r in repeated) _position(context, r)],
            ),
          if (overcome.isNotEmpty)
            Fold(
              title: tr('Já superados', 'Overcome'),
              aside: '${overcome.length}',
              children: [for (final r in overcome) _position(context, r)],
            ),
        ],
      ),
    );
  }

  Widget _position(BuildContext context, Repeated r) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(
      tr(
        '${openingName(r.example.game.opening)}, lance ${r.example.move.moveNumber}',
        '${openingName(r.example.game.opening)}, move ${r.example.move.moveNumber}',
      ),
    ),
    subtitle: Text(
      tr(
        '${r.state.relapse ? 'Retrocedeu, ' : ''}errou ${r.errors} de ${r.reached}',
        '${r.state.relapse ? 'Relapsed, ' : ''}missed ${r.errors} of ${r.reached}',
      ),
      style: TextStyle(color: context.colors.muted),
    ),
    onTap: () => _open(
      context,
      PositionScreen(
        r,
        mood: r.state.overcome ? Mood.content : (r.state.relapse ? Mood.annoyed : Mood.suspicious),
      ),
    ),
  );
}

class PositionScreen extends StatelessWidget {
  const PositionScreen(this.position, {super.key, this.mood = Mood.suspicious});
  final Repeated position;
  final Mood mood;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(lessons[position.example.move.kind]!.title)),
    body: SafeArea(
      child: ListView(
        padding: Gap.page,
        children: [
          Row(
            children: [
              Expanded(child: Note(openingName(position.example.game.opening))),
              KingFace(mood),
            ],
          ),
          Tally(errors: position.errors, reached: position.reached),
          Walkthrough(game: position.example.game, move: position.example.move),
        ],
      ),
    ),
  );
}

class LessonScreen extends StatefulWidget {
  const LessonScreen(this.library, this.kind, this.color, {super.key, this.phase = ''});
  final Library library;
  final String kind, color, phase;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  int index = 0;
  late final List<Mistake> examples;
  late final int count;

  @override
  void initState() {
    super.initState();
    // Os exemplos mais claros primeiro: os que custaram mais. A lista não muda com a análise.
    final all =
        widget.library.insights
            .errors(color: widget.color, kind: widget.kind, phase: widget.phase)
            .toList()
          ..sort((a, b) => b.move.loss.compareTo(a.move.loss));
    count = all.length;
    examples = all.take(20).toList();
    // Quem chega quer saber como evitar: a dica já vem aberta.
    WidgetsBinding.instance.addPostFrameCallback((_) => _showTips());
  }

  Future<void> _showTips() async {
    if (mounted) await _tips(context, lessons[widget.kind]!);
  }

  @override
  Widget build(BuildContext context) {
    final lesson = lessons[widget.kind]!;
    return Scaffold(
      appBar: AppBar(
        title: Text(lesson.title),
        actions: [
          // Parado, mas num verde que salta aos olhos: é onde fica o "como evitar".
          IconButton(
            tooltip: tr('Dicas', 'Tips'),
            icon: const Icon(Icons.info, color: tipGreen, size: 28),
            onPressed: _showTips,
          ),
          IconButton(
            tooltip: tr('Configurações', 'Settings'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _open(context, SettingsScreen(widget.library)),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: Gap.page,
          children: [
            Row(
              children: [
                Expanded(
                  child: Note(
                    tr(
                      'Aconteceu $count ${count == 1 ? 'vez' : 'vezes'}',
                      'Happened $count ${count == 1 ? 'time' : 'times'}',
                    ),
                  ),
                ),
                if (examples.isNotEmpty)
                  KingFace(
                    moodFor(widget.library.insights, examples[index].game, examples[index].move),
                  ),
              ],
            ),
            if (examples.isNotEmpty) ...[
              Walkthrough(
                key: ValueKey(index),
                game: examples[index].game,
                move: examples[index].move,
              ),
              if (examples.length > 1)
                FilledButton.tonal(
                  onPressed: () => setState(() => index = (index + 1) % examples.length),
                  child: Text(
                    tr(
                      'Outro exemplo (${index + 1} de ${examples.length})',
                      'Another example (${index + 1} of ${examples.length})',
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A pergunta, o que não fazer e o que fazer: lidos quando a pessoa quiser.
Future<void> _tips(BuildContext context, Lesson lesson) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(lesson.question, style: Theme.of(context).textTheme.titleMedium),
          Heading(tr('Não faça', "Don't")),
          Text(lesson.avoid),
          Heading(tr('Faça assim', 'Do this')),
          for (var i = 0; i < lesson.todo.length; i++)
            Note('${i + 1}. ${lesson.todo[i]}', color: context.colors.text),
        ],
      ),
    ),
  ),
);

class Games extends StatefulWidget {
  const Games(this.library, {super.key});
  final Library library;

  @override
  State<Games> createState() => _GamesState();
}

class _GamesState extends State<Games> {
  String color = '';

  @override
  Widget build(BuildContext context) {
    final library = widget.library;
    final games = library.games.where((g) => color.isEmpty || g.color == color).toList();
    // Quantas antigas o botão ainda pode pedir, até o teto.
    final more = [
      library.older,
      firstWindow,
      maxWindow - library.window,
    ].reduce((a, b) => a < b ? a : b);
    return ListView.builder(
      padding: Gap.page,
      itemCount: games.length + 1 + (more > 0 ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColorTabs(value: color, onChanged: (c) => setState(() => color = c)),
              const SizedBox(height: Gap.s),
              SyncStatus(library),
              if (games.isEmpty)
                Note(tr('Nenhuma partida com esse filtro.', 'No games match this filter.')),
            ],
          );
        }
        if (i > games.length) {
          return TextButton(
            onPressed: library.analyseOlder,
            child: Text(tr('Analisar mais $more antigas', 'Analyse $more older games')),
          );
        }
        final game = games[i - 1];
        return GameRow(
          game,
          running: library.currentGame == game.id,
          queued: library.queued(game.id),
          showSite: library.username.isNotEmpty && library.lichess.isNotEmpty,
          onTap: () => _open(context, GameScreen(library, game.id)),
          onIgnore: () => _setIgnored(context, library, game.id, !game.ignored),
        );
      },
    );
  }
}

class GameScreen extends StatelessWidget {
  const GameScreen(this.library, this.id, {super.key});
  final Library library;
  final String id;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) {
      final game = library.game(id);
      return Scaffold(
        appBar: AppBar(
          title: Text(game == null ? '' : _against(game)),
          actions: [if (game != null) _IgnoreButton(library, game)],
        ),
        body: SafeArea(child: GameBody(library, id)),
      );
    },
  );
}

/// A análise de uma partida. Também é a aba "Última", com o título dentro da lista.
class GameBody extends StatelessWidget {
  const GameBody(this.library, this.id, {super.key, this.title = false});
  final bool title;
  final Library library;
  final String id;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) {
      final game = library.game(id);
      if (game == null) {
        return Center(child: Text(tr('Partida não encontrada.', 'Game not found.')));
      }
      final takeaway = game.status == GameStatus.done && !game.ignored
          ? library.insights.takeaway(game)
          : null;
      final timeline = game.status == GameStatus.done ? Timeline.of(game) : null;
      return ListView(
        padding: Gap.page,
        children: [
          if (title)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Expanded(child: Heading(_against(game))),
                  _IgnoreButton(library, game),
                ],
              ),
            ),
          Note(
            '${game.opening.isEmpty ? '' : '${openingName(game.opening)}, '}${when(game.playedAt)}',
          ),
          if (game.ignored)
            Note(
              tr(
                'Desconsiderada: não conta nas lições nem nos flashcards.',
                'Ignored: it does not count in lessons or flashcards.',
              ),
              color: context.colors.warn,
            ),
          if (game.status == GameStatus.pending) ...[
            const Center(child: KingFace(Mood.waiting, height: 72)),
            Note(
              library.currentGame == id
                  ? tr(
                      'Analisando com o Stockfish: lance ${library.currentMove}',
                      'Analysing with Stockfish: move ${library.currentMove}',
                    )
                  : library.queued(id)
                  ? tr('Na fila de análise', 'Waiting to be analysed')
                  : tr(
                      'Ainda não analisada: só as partidas mais recentes entram sozinhas.',
                      'Not analysed yet: only your latest games are done automatically.',
                    ),
            ),
            if (!library.queued(id))
              FilledButton(
                onPressed: () => library.analyseGame(id),
                child: Text(tr('Analisar esta partida', 'Analyse this game')),
              ),
            if (library.currentGame == id) const LinearProgressIndicator(),
          ],
          if (timeline != null)
            GameChart(
              game,
              timeline,
              key: ValueKey(id),
              mood: (move) => moodFor(library.insights, game, move),
              // Cada erro seu visto aqui conta para a meta do dia.
              onErrorSeen: (move) async {
                await library.streak.seeError(move.position);
                if (context.mounted) offerKing(context, library.streak);
              },
            ),
          if (game.status == GameStatus.done)
            Note(
              '${_count(game.count('blunder'), tr('erro grave', 'blunder'), tr('erros graves', 'blunders'))}, '
              '${_count(game.count('mistake'), tr('erro', 'mistake'), tr('erros', 'mistakes'))}, '
              '${_count(game.count('inaccuracy'), tr('imprecisão', 'inaccuracy'), tr('imprecisões', 'inaccuracies'))}',
            ),
          // Uma linha só: a tela da partida precisa caber quase sem rolar.
          if (takeaway != null)
            Fold(
              title: tr(
                'Para a próxima: ${takeaway.lesson.title}',
                'For next time: ${takeaway.lesson.title}',
              ),
              children: [
                if (takeaway.relapse)
                  Note(tr('Retrocedeu: este erro tinha sumido', 'Relapsed: this error was gone')),
                if (takeaway.timesBefore > 0)
                  Note(
                    tr(
                      '${_count(takeaway.timesBefore, 'vez', 'vezes')} antes',
                      '${_count(takeaway.timesBefore, 'time', 'times')} before',
                    ),
                  ),
                Note(takeaway.lesson.question, color: context.colors.warn),
                Text(takeaway.lesson.avoid),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => _open(context, LessonScreen(library, takeaway.move.kind, '')),
                  child: Text(tr('Como evitar', 'How to avoid it')),
                ),
              ],
            ),
        ],
      );
    },
  );
}

void _setIgnored(BuildContext context, Library library, String id, bool ignored) {
  library.setIgnored(id, ignored);
  final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
  if (!ignored) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(tr('Partida desconsiderada', 'Game ignored')),
      persist: false,
      action: SnackBarAction(
        label: tr('Desfazer', 'Undo'),
        onPressed: () => library.setIgnored(id, false),
      ),
    ),
  );
}

class _IgnoreButton extends StatelessWidget {
  const _IgnoreButton(this.library, this.game);
  final Library library;
  final Game game;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: game.ignored
        ? tr('Voltar a considerar', 'Count it again')
        : tr('Desconsiderar esta partida', 'Ignore this game'),
    icon: Icon(game.ignored ? Icons.undo : Icons.block, color: context.colors.muted),
    onPressed: () => _setIgnored(context, library, game.id, !game.ignored),
  );
}

String _against(Game game) => tr(
  '${resultLabel[game.result]} contra ${game.opponent}',
  '${resultLabel[game.result]} against ${game.opponent}',
);

String _count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
