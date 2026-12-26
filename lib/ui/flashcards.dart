/// Flashcards: uma tela de começo e, na sessão, o tabuleiro parado no mesmo lugar com a
/// resposta aparecendo embaixo.
library;

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart' hide Move;
import 'package:flutter/material.dart';

import '../core/board.dart';
import '../core/insights.dart' as core;
import '../core/l10n.dart';
import '../core/lessons.dart';
import '../core/library.dart';
import '../core/models.dart';
import '../core/openings.dart';
import '../core/training.dart';
import 'king.dart';
import 'streak.dart';
import 'theme.dart';
import 'widgets.dart';

class TrainScreen extends StatelessWidget {
  const TrainScreen(this.library, this.kind, this.color, {super.key, this.phase = ''});
  final Library library;
  final String kind, color, phase;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(lessons[kind]?.title ?? phaseNames[phase] ?? tr('Treino', 'Practice')),
    ),
    body: SafeArea(
      child: Flashcards(library, kind: kind, color: color, phase: phase),
    ),
  );
}

class Flashcards extends StatefulWidget {
  const Flashcards(this.library, {super.key, this.kind = '', this.color = '', this.phase = ''});
  final Library library;
  final String kind, color, phase;

  @override
  State<Flashcards> createState() => _FlashcardsState();
}

class _FlashcardsState extends State<Flashcards> {
  late String color = widget.color;
  List<core.Repeated>? cards; // a sessão em andamento
  int index = 0, hits = 0, streak = 0;
  bool answered = false; // o rei do fundo dá lugar ao que reage à resposta

  Session _session() => buildSession(
    widget.library.insights,
    widget.library.schedule,
    DateTime.now().toUtc(),
    color: color,
    kind: widget.kind,
    phase: widget.phase,
  );

  /// Sem nada vencido, a revisão extra ignora a agenda: o dia ainda pode ser cumprido.
  void _start({bool extra = false}) => setState(() {
    cards = extra
        ? buildSession(
            widget.library.insights,
            const {},
            DateTime.now().toUtc(),
            color: color,
            kind: widget.kind,
            phase: widget.phase,
          ).cards
        : _session().cards;
    index = 0;
    hits = 0;
    streak = 0;
    answered = false;
  });

  @override
  Widget build(BuildContext context) {
    final running = cards;
    if (running != null && index < running.length) {
      final current = index;
      return KingBackdrop(
        eyes: 70,
        show: !answered,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.l, Gap.xs, Gap.l, 0),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: tr('Sair do treino', 'Leave practice'),
                    onPressed: () => setState(() {
                      cards = null;
                      answered = false;
                    }),
                    icon: const Icon(Icons.close),
                  ),
                  Expanded(child: LinearProgressIndicator(value: index / running.length)),
                  Note(
                    tr(
                      '  ${index + 1} de ${running.length}',
                      '  ${index + 1} of ${running.length}',
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Flashcard(
                  widget.library,
                  running[index],
                  key: ValueKey(index),
                  streak: streak,
                  onAnswer: () => setState(() => answered = true),
                  // Dois toques no mesmo instante não podem pular um cartão.
                  onDone: (correct) {
                    if (index != current) return;
                    setState(() {
                      if (correct) hits++;
                      streak = correct ? streak + 1 : 0;
                      answered = false;
                      index++;
                    });
                    if (index == running.length) offerKing(context, widget.library.streak);
                  },
                ),
              ),
            ],
          ),
        ),
      );
    }
    final session = _session();
    return ListView(
      padding: Gap.page,
      children: [
        ColorTabs(value: color, onChanged: (c) => setState(() => color = c)),
        const SizedBox(height: Gap.m),
        StreakLine(widget.library.streak),
        const SizedBox(height: Gap.xl),
        if (running != null) ...[
          Heading(
            tr('Você acertou $hits de ${running.length}.', 'You got $hits of ${running.length}.'),
          ),
          if (session.cards.isNotEmpty)
            FilledButton(
              onPressed: () => _start(),
              child: Text(tr('Continuar treinando', 'Keep practicing')),
            ),
        ] else if (session.cards.isNotEmpty) ...[
          Icon(Icons.style_outlined, size: 56, color: context.colors.brand),
          Text(
            session.cards.length == 1
                ? tr('1 posição para revisar', '1 position to review')
                : tr(
                    '${session.cards.length} posições para revisar',
                    '${session.cards.length} positions to review',
                  ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          Note(
            tr(
              'Posições das suas partidas. Jogue o lance que você faria.',
              'Positions from your games. Play the move you would make.',
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => _start(), child: Text(tr('Começar', 'Start'))),
        ] else if (session.total == 0)
          Note(
            tr(
              'Não há posições para revisar aqui. Elas aparecem depois que suas partidas forem '
                  'analisadas.',
              'No positions to review here. They show up after your games are analysed.',
            ),
          )
        else
          Note(
            session.nextDue == null
                ? tr('Você está em dia.', "You're all caught up.")
                : tr(
                    'Você está em dia. A próxima revisão é em ${when(session.nextDue!)}.',
                    "You're all caught up. Next review: ${when(session.nextDue!)}.",
                  ),
          ),
        if (session.cards.isEmpty && session.total > 0)
          OutlinedButton(
            onPressed: () => _start(extra: true),
            child: Text(tr('Revisão extra', 'Extra review')),
          ),
        const SizedBox(height: 24),
        KingPeek(
          mood: running == null
              ? Mood.curious
              : (hits == running.length
                    ? Mood.radiant
                    : (hits * 2 >= running.length ? Mood.content : Mood.waiting)),
        ),
      ],
    );
  }
}

/// O que dá para rever no mesmo tabuleiro depois de responder.
typedef _View = ({String label, core.Step step, bool best});

/// Um cartão: o tabuleiro fica parado (arrastar uma peça não rola a tela) e só o que vem
/// embaixo dele rola.
class Flashcard extends StatefulWidget {
  const Flashcard(
    this.library,
    this.item, {
    super.key,
    required this.onDone,
    this.onAnswer,
    this.streak = 0,
  });
  final VoidCallback? onAnswer;
  final int streak; // acertos seguidos antes deste cartão
  final Library library;
  final core.Repeated item;
  final ValueChanged<bool> onDone;

  @override
  State<Flashcard> createState() => _FlashcardState();
}

class _FlashcardState extends State<Flashcard> {
  late final Move move = widget.item.example.move;
  late final Position position = fromFen(move.fen);
  late final ChessboardController controller = ChessboardController(game: _data(position, true));

  NormalMove? tried;
  Answer? answer;
  List<_View> views = [];
  int shown = 0;
  bool checking = false;
  String error = '';

  GameData _data(Position pos, bool playable) {
    final targets = <Square, Set<Square>>{
      for (final from in pos.board.bySide(pos.turn).squares)
        from: pos.legalMovesOf(from).squares.toSet(),
    };
    // No roque, tocar na casa onde o rei para também vale.
    for (final entry in targets.entries) {
      if (pos.board.roleAt(entry.key) != Role.king) continue;
      for (final to in [...entry.value]) {
        if (pos.board.bySide(pos.turn).has(to)) {
          entry.value.add(landing(pos, NormalMove(from: entry.key, to: to)));
        }
      }
    }
    return GameData(
      fen: pos.fen,
      playerSide: !playable
          ? PlayerSide.none
          : (pos.turn == Side.white ? PlayerSide.white : PlayerSide.black),
      sideToMove: pos.turn,
      validMoves: targets,
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _send(NormalMove? played) async {
    if (checking || answer != null) return;
    final normal = played == null ? null : position.normalizeMove(played) as NormalMove;
    setState(() {
      tried = normal;
      checking = true;
      error = '';
    });
    final after = normal == null ? position : position.playUnchecked(normal);
    controller.updatePosition(_data(after, false), animate: false);
    try {
      final result = await judge(
        move,
        normal == null ? null : uciOf(position, normal),
        widget.library.evaluate,
      );
      await widget.library.review(move.position, result.correct);
      if (!mounted) return;
      setState(() {
        answer = result;
        views = _views(result);
        shown = 0;
        checking = false;
      });
      widget.onAnswer?.call();
    } catch (_) {
      if (!mounted) return;
      controller.updatePosition(_data(position, true), animate: false);
      setState(() {
        tried = null;
        checking = false;
        error = tr(
          'Não consegui conferir o lance. Tente de novo.',
          "Couldn't check the move. Try again.",
        );
      });
    }
  }

  List<_View> _views(Answer a) {
    final real = {for (final s in core.steps(move)) s.key: s};
    final better = [
      if (real['better'] != null)
        (label: tr('O melhor', 'The best'), step: real['better']!, best: true),
    ];
    if (a.correct) {
      // A peça fica onde a pessoa pôs; o outro lance só aparece se ela pedir.
      if (a.isBest) return better;
      final from = tried!.from.name, to = landing(position, tried!).name;
      final mine = core.Step('played', position.playUnchecked(tried!).fen, from, to, '');
      return [(label: tr('Seu lance', 'Your move'), step: mine, best: false), ...better];
    }
    final mine = a.attempt == null ? real : {for (final s in core.steps(a.attempt!)) s.key: s};
    return [
      (
        label: a.attempt == null ? tr('Na partida', 'In the game') : tr('Seu lance', 'Your move'),
        step: mine['played']!,
        best: false,
      ),
      if (mine['punished'] != null)
        (label: tr('A resposta', 'The reply'), step: mine['punished']!, best: false),
      ...better,
    ];
  }

  Mood _mood(Answer a) {
    if (a.correct) return widget.streak >= 2 ? Mood.radiant : Mood.content;
    if (tried == null) return Mood.waiting;
    return widget.item.state.relapse ? Mood.annoyed : Mood.suspicious;
  }

  String _headline(Answer a) {
    final best = describe(position, parseUci(position, move.bestLine.first)!);
    if (a.isBest) return tr('É o melhor lance: $best.', "That's the best move: $best.");
    final mine = tried == null ? '' : describe(position, tried!);
    if (a.correct) return tr('Bom lance: $mine.', 'Good move: $mine.');
    if (tried != null) return tr('Você jogou $mine.', 'You played $mine.');
    return tr('O certo era $best.', 'The right move was $best.');
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final game = item.example.game;
    final result = answer;
    final view = views.isEmpty ? null : views[shown].step;
    final side = game.color == 'white' ? Side.white : Side.black;
    const colors = ChessboardColorScheme.green;
    return LayoutBuilder(
      builder: (context, box) {
        // Deitado, o tabuleiro vai para o lado: embaixo do título não sobraria altura.
        final wide = box.maxWidth > box.maxHeight;
        // Sobra lugar para o título, o botão e um pouco do texto mesmo com a letra grande.
        final reserved = 90 + MediaQuery.textScalerOf(context).scale(110);
        final size =
            (wide
                    ? [box.maxHeight - 8, box.maxWidth * 0.55, 440.0]
                    : [box.maxWidth, box.maxHeight * 0.56, box.maxHeight - reserved, 440.0])
                .reduce((a, b) => a < b ? a : b)
                .clamp(0.0, 440.0);
        final board = Center(
          child: view == null
              ? Chessboard(
                  size: size,
                  controller: controller,
                  orientation: side,
                  settings: const ChessboardSettings(
                    colorScheme: colors,
                    enableCoordinates: true,
                    autoQueenPromotion: true,
                  ),
                  onMove: (played, {viaDragAndDrop}) => _send(played as NormalMove),
                )
              : StaticChessboard(
                  size: size,
                  orientation: side,
                  fen: view.fen,
                  settings: const StaticChessboardSettings(
                    colorScheme: colors,
                    enableCoordinates: true,
                  ),
                  shapes: {
                    if (view.from != null)
                      Arrow(
                        color: (result!.correct || views[shown].best ? arrowGood : bad).withValues(
                          alpha: 0.85,
                        ),
                        orig: Square.parse(view.from!)!,
                        dest: Square.parse(view.to!)!,
                      ),
                  },
                ),
        );
        final header = <Widget>[
          Text(
            tr(
              'Você joga de ${side == Side.white ? 'brancas' : 'pretas'}',
              'You play ${side == Side.white ? 'White' : 'Black'}',
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          Text(
            '${game.opening.isEmpty ? '' : '${openingName(game.opening)}, '}'
            '${tr('lance', 'move')} ${move.moveNumber}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: context.colors.muted),
          ),
        ];
        final below = <Widget>[
          Expanded(
            child: ListView(
              key: ValueKey(result == null),
              padding: const EdgeInsets.only(bottom: 12),
              children: [
                if (item.state.relapse)
                  Note(
                    tr(
                      'Retrocedeu: você tinha corrigido esta e errou de novo.',
                      'Relapsed: you had fixed this one and missed it again.',
                    ),
                  ),
                if (result == null) ...[
                  Text(
                    tr(
                      'Qual é o seu lance? Arraste a peça ou toque nela.',
                      "What's your move? Drag a piece or tap it.",
                    ),
                  ),
                  if (checking) Note(tr('Conferindo…', 'Checking…')),
                  if (error.isNotEmpty) Note(error, color: context.colors.bad),
                  OutlinedButton(
                    onPressed: checking ? null : () => _send(null),
                    child: Text(tr('Não sei, mostrar', "I don't know, show me")),
                  ),
                ] else ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          result.correct
                              ? tr('✓ Certo', '✓ Correct')
                              : (tried == null
                                    ? tr('Resposta', 'Answer')
                                    : tr('✗ Errado', '✗ Wrong')),
                          style: TextStyle(
                            color: result.correct ? context.colors.good : context.colors.bad,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      KingFace(_mood(result), height: 44),
                    ],
                  ),
                  Note(_headline(result), color: context.colors.text),
                  if (result.why.isNotEmpty) Text(result.why),
                  if (result.comparison.isNotEmpty) Note(result.comparison),
                  if (result.correct && views.length > 1)
                    OutlinedButton(
                      onPressed: () => setState(() => shown = 1 - shown),
                      child: Text(
                        shown == 1
                            ? tr('Voltar ao meu lance', 'Back to my move')
                            : (result.equal
                                  ? tr('Ver o outro lance', 'See the other move')
                                  : tr('Ver o melhor lance', 'See the best move')),
                      ),
                    ),
                  if (!result.correct && views.length > 1)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Wrap(
                        spacing: 8,
                        children: [
                          for (var i = 0; i < views.length; i++)
                            ChoiceChip(
                              label: Text(views[i].label),
                              selected: i == shown,
                              onSelected: (_) => setState(() => shown = i),
                            ),
                        ],
                      ),
                    ),
                  if (view != null && !result.correct) Note(view.text),
                  Note(
                    tr(
                      'Você já errou aqui ${item.errors == 1 ? '1 vez' : '${item.errors} vezes'}. '
                          'Antes de jogar, pergunte: ${lessons[move.kind]!.question}',
                      "You've missed this ${item.errors == 1 ? '1 time' : '${item.errors} times'}. "
                          'Before moving, ask: ${lessons[move.kind]!.question}',
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Fora da rolagem, para estar sempre à mão.
          if (result != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FilledButton(
                onPressed: () => widget.onDone(result.correct),
                child: Text(tr('Próxima', 'Next')),
              ),
            ),
        ];
        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              board,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [...header, ...below],
                ),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [...header, board, const SizedBox(height: 8), ...below],
        );
      },
    );
  }
}
