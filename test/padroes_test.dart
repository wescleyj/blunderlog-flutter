import 'dart:io';

import 'package:blunderlog/core/library.dart';
import 'package:blunderlog/core/models.dart';
import 'package:blunderlog/core/patterns.dart';
import 'package:blunderlog/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/data.dart';

/// Histórico inventado que dá o que dizer em quase todas as perguntas.
Game mixed(int n) {
  final month = n < 10 ? 10 : (n < 20 ? 11 : 12);
  final white = n.isEven;
  final won = white ? n % 4 == 0 : n % 6 == 1;
  Move move(int ply, String phase, {bool hung = false, double before = 50}) => Move(
    ply: ply,
    fen: '4k3/8/8/3r4/8/8/3Q4/4K3 w - - 0 1',
    uci: 'e1f1',
    phase: phase,
    winBefore: before,
    winAfter: hung ? before - 30 : before,
    loss: hung ? 30 : 0,
    severity: hung ? 'blunder' : '',
    kind: hung ? 'hung_piece' : '',
    detail: hung ? const {'piece': 'knight', 'square': 'd5'} : const {},
    bestLine: const ['d2d5'],
  );
  return Game(
    id: 'm$n',
    url: '',
    pgn: '[Termination "rival won by ${n % 3 == 0 ? 'resignation' : 'checkmate'}"]\n$samplePgn',
    color: white ? 'white' : 'black',
    result: won ? 'win' : 'loss',
    opponent: 'rival',
    timeClass: 'blitz',
    baseSeconds: 180,
    increment: 2,
    opening: 'Abertura Italiana',
    playedAt: DateTime.utc(2026, month, 1 + n % 10, 12),
    status: GameStatus.done,
    deep: true,
    moves: [
      for (var i = 0; i < 8; i++) move(i, 'opening', hung: i == 0 || (i == 1 && month == 10)),
      for (var i = 8; i < 18; i++) move(i, 'middlegame', before: n % 2 == 0 ? 85 : 50),
      for (var i = 18; i < 24; i++) move(i, 'endgame'),
    ],
  );
}

void main() {
  final games = [for (var n = 0; n < 30; n++) mixed(n)];

  test('cada pergunta diz se é problema, se vai bem ou se falta dado', () {
    final found = {for (final q in patterns(games)) q.key: q};
    expect(found['pieces']!.tile!.value, 'Cavalo');
    expect(found['phases']!.tile!.value, 'Abertura');
    expect(found['progress']!.verdict, Verdict.ok);
    expect(found['progress']!.tile!.value, 'Melhorando');
    expect(found['speed']!.verdict, Verdict.unknown);
    for (final q in found.values) {
      // Só o que vai mal (e a evolução) tem bloco para mostrar.
      if (q.key != 'progress') expect(q.tile != null, q.verdict == Verdict.problem, reason: q.key);
    }
    for (final q in patterns([played(1, true)])) {
      expect(q.verdict, Verdict.unknown, reason: q.key);
    }
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final library = Library(Directory.systemTemp, startEngine: () => throw StateError('sem motor'));
    library.username = 'aluno';
    library.lastSync = DateTime.now().toUtc();
    for (final game in games) {
      library.addForTest(game);
    }
    await tester.pumpWidget(BlunderlogApp(library));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Padrões'));
    await tester.pumpAndSettle();
  }

  Finder list() => find.byType(Scrollable).first;

  testWidgets('o destaque nomeia a peça e cada bloco abre os números', (tester) async {
    await open(tester);
    expect(find.text('Cavalo pendurado'), findsOneWidget);
    expect(find.textContaining('peças que você deixou soltas'), findsOneWidget);
    // A peça já está no destaque: sem bloco repetido.
    expect(find.text('Peças penduradas'), findsNothing);
    await tester.tap(find.text('Cavalo pendurado'));
    await tester.pumpAndSettle();
    expect(find.text('Peças penduradas'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    for (final label in ['Fase', 'Evolução']) {
      await tester.scrollUntilVisible(find.text(label), 100, scrollable: list());
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('filtro por cor e letra grande não quebram', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester);
    for (final color in ['Brancas', 'Pretas', 'Todas']) {
      await tester.tap(find.text(color));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('juntando dados'),
        150,
        scrollable: list(),
      );
      expect(tester.takeException(), isNull, reason: color);
      await tester.scrollUntilVisible(find.text(color), -150, scrollable: list());
      await tester.ensureVisible(find.text(color));
      await tester.pumpAndSettle();
    }
  });

  test('relógio e pressa: tempo que sobra nas derrotas e pensado antes do erro grave', () {
    Game timed(int n, {int base = 600}) {
      final game = mixed(n);
      return Game(
        id: 't$base-$n',
        url: '',
        pgn: '[Termination "rival won by resignation"]\n1. e4 {[%clk 0:08:00]} e5 {[%clk 0:09:00]}',
        color: game.color,
        result: 'loss',
        opponent: 'rival',
        timeClass: base == 600 ? 'rapid' : 'bullet',
        baseSeconds: base,
        increment: 0,
        opening: game.opening,
        playedAt: game.playedAt,
        status: GameStatus.done,
        moves: [
          for (final m in game.moves)
            Move(
              ply: m.ply,
              fen: m.fen,
              uci: m.uci,
              phase: m.phase,
              winBefore: m.winBefore,
              winAfter: m.winAfter,
              loss: m.loss,
              severity: m.severity,
              kind: m.kind,
              detail: m.detail,
              clockBefore: base * 0.9,
              secondsSpent: base / 100,
            ),
        ],
      );
    }

    final games = [
      for (var n = 0; n < 20; n++) timed(n),
      for (var n = 0; n < 6; n++) timed(n, base: 60),
    ];
    final found = {for (final q in patterns(games)) q.key: q};
    final clock = found['clock']!, speed = found['speed']!;
    expect(clock.tile!.value, '89%');
    expect(clock.answer, contains('20 de 20'));
    expect(clock.scope, 'Rápida · 10 min · 20 partidas');
    expect(clock.facts, contains('A partida inteira costuma durar 3 min.'));
    expect(speed.tile!.value, '6 s');
    expect(speed.scope, clock.scope);
  });
}
