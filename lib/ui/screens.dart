/// As telas: início (usuário), lições, lição de um tipo, partidas e uma partida.
library;

import 'package:flutter/material.dart';

import '../core/insights.dart';
import '../core/lessons.dart';
import '../core/library.dart';
import '../core/models.dart';
import '../core/swings.dart';
import 'flashcards.dart';
import 'game_chart.dart';
import 'king.dart';
import 'settings.dart';
import 'streak.dart';
import 'theme.dart';
import 'widgets.dart';

void _open(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

/// Primeira abertura: cada pessoa digita o próprio usuário.
class Welcome extends StatefulWidget {
  const Welcome(this.library, {super.key});
  final Library library;

  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _start() {
    if (_name.text.trim().isNotEmpty) widget.library.sync(_name.text);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: KingFace(Mood.content, height: 88),
                ),
                const Text(
                  'Blunderlog',
                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800),
                ),
                const Note(
                  'Descubra os erros que você mais repete. Suas partidas são analisadas '
                  'aqui no celular.',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _name,
                  maxLength: 25,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.go,
                  onSubmitted: (_) => _start(),
                  decoration: const InputDecoration(
                    labelText: 'Seu usuário no Chess.com',
                    border: OutlineInputBorder(),
                  ),
                ),
                FilledButton(
                  onPressed: widget.library.importing ? null : _start,
                  child: const Text('Importar partidas'),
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
        padding: const EdgeInsets.all(12),
        children: [
          ColorTabs(value: color, onChanged: (c) => setState(() => color = c)),
          PhaseChips(value: phase, onChanged: (p) => setState(() => phase = p)),
          SyncStatus(library),
          if (phase.isNotEmpty && ranking.isNotEmpty)
            FilledButton(
              onPressed: () => _open(context, TrainScreen(library, '', color, phase: phase)),
              child: Text('Treinar ${phaseNames[phase]!.toLowerCase()}'),
            ),
          if (ranking.isEmpty)
            Note(
              library.analysed == 0
                  ? 'As lições aparecem aqui conforme as partidas forem analisadas.'
                  : phase.isEmpty
                  ? 'Nenhum ponto fraco nas últimas partidas.'
                  : 'Nenhum ponto fraco nessa parte da partida.',
            ),
          if (ranking.isNotEmpty) const Heading('Pontos fracos (últimas 30 partidas)'),
          if (ranking.isNotEmpty) const Note('o mais urgente primeiro'),
          for (final row in ranking)
            Fold(
              key: ValueKey(row.kind),
              title: lessons[row.kind]!.title,
              aside: row.relapse ? 'Retrocedeu' : '${row.recent}×',
              meter: row.recent / most,
              alert: row.relapse,
              children: [
                Text(lessons[row.kind]!.what),
                if (row.trend == 'down') const Note('Diminuindo', color: good),
                if (row.trend == 'up') const Note('Aumentando', color: bad),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () =>
                      _open(context, TrainScreen(library, row.kind, color, phase: phase)),
                  child: const Text('Treinar'),
                ),
                const SizedBox(height: 8),
                FilledButton.tonal(
                  onPressed: () =>
                      _open(context, LessonScreen(library, row.kind, color, phase: phase)),
                  child: const Text('Como evitar'),
                ),
              ],
            ),
          if (repeated.isNotEmpty || overcome.isNotEmpty) const Heading('Revisar também'),
          if (repeated.isNotEmpty)
            Fold(
              title: 'Posições repetidas',
              aside: relapses > 0
                  ? '$relapses ${relapses == 1 ? 'retrocedeu' : 'retrocederam'}'
                  : '${repeated.length}',
              alert: relapses > 0,
              children: [for (final r in repeated) _position(context, r)],
            ),
          if (overcome.isNotEmpty)
            Fold(
              title: 'Já superados',
              aside: '${overcome.length}',
              children: [for (final r in overcome) _position(context, r)],
            ),
        ],
      ),
    );
  }

  Widget _position(BuildContext context, Repeated r) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text('${r.example.game.opening}, lance ${r.example.move.moveNumber}'),
    subtitle: Text(
      '${r.state.relapse ? 'Retrocedeu, ' : ''}errou ${r.errors} de ${r.reached}',
      style: const TextStyle(color: muted),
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
        padding: const EdgeInsets.all(12),
        children: [
          Row(
            children: [
              Expanded(child: Note(position.example.game.opening)),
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
    // Só se chega aqui pelo "Como evitar": a dica já vem aberta.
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
            tooltip: 'Dicas',
            icon: const Icon(Icons.info, color: tipGreen, size: 28),
            onPressed: _showTips,
          ),
          IconButton(
            tooltip: 'Configurações',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _open(context, SettingsScreen(widget.library)),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Row(
              children: [
                Expanded(child: Note('Aconteceu $count ${count == 1 ? 'vez' : 'vezes'}')),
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
                  child: Text('Outro exemplo (${index + 1} de ${examples.length})'),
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
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(lesson.question, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          const Heading('Não faça'),
          Text(lesson.avoid),
          const Heading('Faça assim'),
          for (var i = 0; i < lesson.todo.length; i++)
            Note('${i + 1}. ${lesson.todo[i]}', color: text),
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
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: games.length + 1 + (library.older > 0 ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColorTabs(value: color, onChanged: (c) => setState(() => color = c)),
              SyncStatus(library),
              if (games.isEmpty) const Note('Nenhuma partida com esse filtro.'),
            ],
          );
        }
        if (i > games.length) {
          final more = library.older < firstWindow ? library.older : firstWindow;
          return TextButton(
            onPressed: library.analyseOlder,
            child: Text('Analisar mais $more antigas'),
          );
        }
        final game = games[i - 1];
        return GameRow(
          game,
          running: library.currentGame == game.id,
          queued: library.queued(game.id),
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
          title: Text(game == null ? '' : '${resultLabel[game.result]} contra ${game.opponent}'),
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
        return const Center(child: Text('Partida não encontrada.'));
      }
      final takeaway = game.status == GameStatus.done && !game.ignored
          ? library.insights.takeaway(game)
          : null;
      final timeline = game.status == GameStatus.done ? Timeline.of(game) : null;
      return ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (title)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Expanded(child: Heading('${resultLabel[game.result]} contra ${game.opponent}')),
                  _IgnoreButton(library, game),
                ],
              ),
            ),
          Note('${game.opening.isEmpty ? '' : '${game.opening}, '}${when(game.playedAt)}'),
          if (game.ignored)
            const Note('Desconsiderada: não conta nas lições nem nos flashcards.', color: warn),
          if (game.status == GameStatus.pending) ...[
            const Center(child: KingFace(Mood.waiting, height: 72)),
            Note(
              library.currentGame == id
                  ? 'Analisando com o Stockfish: lance ${library.currentMove}'
                  : library.queued(id)
                  ? 'Na fila de análise'
                  : 'Ainda não analisada: só as partidas mais recentes entram sozinhas.',
            ),
            if (!library.queued(id))
              FilledButton(
                onPressed: () => library.analyseGame(id),
                child: const Text('Analisar esta partida'),
              ),
            if (library.currentGame == id) const LinearProgressIndicator(color: brand),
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
              '${_count(game.count('blunder'), 'erro grave', 'erros graves')}, '
              '${_count(game.count('mistake'), 'erro', 'erros')}, '
              '${_count(game.count('inaccuracy'), 'imprecisão', 'imprecisões')}',
            ),
          // Uma linha só: a tela da partida precisa caber quase sem rolar.
          if (takeaway != null)
            Fold(
              title: 'Para a próxima: ${takeaway.lesson.title}',
              children: [
                if (takeaway.relapse) const Note('Retrocedeu: este erro tinha sumido'),
                if (takeaway.timesBefore > 0)
                  Note('${_count(takeaway.timesBefore, 'vez', 'vezes')} antes'),
                Note(takeaway.lesson.question, color: warn),
                Text(takeaway.lesson.avoid),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => _open(context, LessonScreen(library, takeaway.move.kind, '')),
                  child: const Text('Como evitar'),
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
      content: const Text('Partida desconsiderada'),
      persist: false,
      action: SnackBarAction(label: 'Desfazer', onPressed: () => library.setIgnored(id, false)),
    ),
  );
}

class _IgnoreButton extends StatelessWidget {
  const _IgnoreButton(this.library, this.game);
  final Library library;
  final Game game;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: game.ignored ? 'Voltar a considerar' : 'Desconsiderar esta partida',
    icon: Icon(game.ignored ? Icons.undo : Icons.block, color: muted),
    onPressed: () => _setIgnored(context, library, game.id, !game.ignored),
  );
}

String _count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
