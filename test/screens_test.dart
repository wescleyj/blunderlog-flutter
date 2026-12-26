import 'dart:io';

import 'package:blunderlog/core/king_widget.dart';
import 'package:blunderlog/core/insights.dart';
import 'package:blunderlog/core/library.dart';
import 'package:blunderlog/main.dart';
import 'package:blunderlog/ui/king.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/data.dart';

void main() {
  Future<Library> open(WidgetTester tester, {bool filled = true}) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final library = Library(Directory.systemTemp, startEngine: () => throw StateError('sem motor'));
    if (filled) {
      library.username = 'aluno';
      library.lastSync = DateTime.now().toUtc();
      for (final n in [1, 2]) {
        final game = played(n, true);
        library.addForTest(game);
      }
    }
    await tester.pumpWidget(BlunderlogApp(library));
    await tester.pumpAndSettle();
    return library;
  }

  testWidgets('primeira abertura pede o usuário, sem sugerir ninguém', (tester) async {
    await open(tester, filled: false);
    expect(find.text('Importar partidas'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '');
  });

  testWidgets('lições, última partida e partidas cabem num celular pequeno', (tester) async {
    await open(tester);
    expect(find.text('Material de graça ignorado'), findsOneWidget);
    await tester.tap(find.text('Material de graça ignorado'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Como evitar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Como evitar'));
    await tester.pumpAndSettle();
    // Quem chega por "Como evitar" já encontra a dica aberta.
    expect(find.text('Não faça'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Seu lance').hitTestable(), findsOneWidget);
    expect(find.text('Não faça'), findsNothing);
    await tester.tap(find.byTooltip('Dicas'));
    await tester.pumpAndSettle();
    expect(find.text('Não faça'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Última'));
    await tester.pumpAndSettle();
    expect(find.text('Derrota contra rival'), findsOneWidget);
    expect(find.byKey(const Key('curva')), findsOneWidget);
    await tester.tap(find.byKey(const Key('curva')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Começar'));
    await tester.pumpAndSettle();
    expect(find.text('Você joga de brancas'), findsOneWidget);
    await tester.tap(find.text('Não sei, mostrar'));
    await tester.pump();

    await tester.tap(find.text('Partidas'));
    await tester.pumpAndSettle();
    expect(find.text('rival'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('letra grande do sistema não quebra as telas', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester);
    for (final tab in ['Última', 'Flashcards', 'Padrões', 'Partidas']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      if (tab == 'Flashcards') {
        await tester.scrollUntilVisible(
          find.text('Começar'),
          100,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.text('Começar'));
        await tester.pumpAndSettle();
      }
    }
    await tester.tap(find.byTooltip('Configurações'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Procurar atualização'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('as lições filtram pela parte da partida', (tester) async {
    await open(tester);
    await tester.tap(find.text('Abertura'));
    await tester.pumpAndSettle();
    expect(find.text('Nenhum ponto fraco nessa parte da partida.'), findsOneWidget);
    await tester.tap(find.text('Meio-jogo'));
    await tester.pumpAndSettle();
    expect(find.text('Treinar meio-jogo'), findsOneWidget);
  });

  testWidgets('desconsiderar na lista não abre a partida e dá para desfazer', (tester) async {
    final library = await open(tester);
    library.username = 'aluno';
    Directory('${Directory.systemTemp.path}/partidas/aluno').createSync(recursive: true);
    await tester.tap(find.text('Partidas'));
    await tester.pumpAndSettle();
    // A tela muda na hora; a gravação em disco é conferida no teste do acervo.
    await tester.tap(find.byTooltip('Desconsiderar esta partida').first);
    await tester.pumpAndSettle();
    expect(find.text('Desconsiderada'), findsOneWidget);
    expect(find.text('Partida desconsiderada'), findsOneWidget);
    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(find.text('Desconsiderada'), findsNothing);
    // Deixa o aviso terminar antes de desmontar a tela.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  testWidgets('padrões mostra as respostas e abre os números', (tester) async {
    await open(tester);
    await tester.tap(find.text('Padrões'));
    await tester.pumpAndSettle();
    expect(find.text('O que mais te custa'), findsOneWidget);
    expect(find.text('Material de graça ignorado'), findsOneWidget);
    final waiting = find.textContaining('juntando dados');
    await tester.ensureVisible(waiting);
    await tester.pumpAndSettle();
    await tester.tap(waiting);
    await tester.pumpAndSettle();
    expect(find.text('Fase da partida'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('os flashcards mostram a meta do dia e o widget sem suporte só explica', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(kingChannel, (_) async => null);
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(kingChannel, null),
    );
    await open(tester);
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();
    expect(find.text('Revise 1 erro para começar uma sequência'), findsOneWidget);
    await tester.tap(find.byTooltip('Configurações'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Adicionar à tela inicial'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Adicionar à tela inicial'));
    await tester.pumpAndSettle();
    expect(find.textContaining('segure a tela inicial'), findsOneWidget);
  });

  testWidgets('o rei aparece ao fundo ou no canto, sem tomar o toque', (tester) async {
    await open(tester);
    expect(find.byType(KingBackdrop), findsOneWidget);
    expect(find.byType(KingPeek), findsNothing);
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();
    expect(find.byType(KingBackdrop), findsNothing);
    expect(find.byType(KingPeek), findsOneWidget);
    await tester.tap(find.text('Começar'));
    await tester.pumpAndSettle();
    expect(find.byType(KingBackdrop), findsOneWidget);
    expect(find.byType(KingPeek), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('o rei pergunta a meta uma vez, com 3 já marcado', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final library = Library(Directory.systemTemp, startEngine: () => throw StateError('sem motor'))
      ..username = 'aluno'
      ..lastSync = DateTime.now().toUtc();
    await tester.pumpWidget(BlunderlogApp(library, askGoal: true));
    await tester.pumpAndSettle();
    expect(find.text('Quantos erros você quer rever por dia?'), findsOneWidget);
    await tester.tap(find.text('10'));
    await tester.tap(find.text('Pronto'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(library.streak.goal, 10);
    expect(find.text('Quantos erros você quer rever por dia?'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('um rei por tela: o do fundo dá lugar à reação da resposta', (tester) async {
    await open(tester);
    Directory('${Directory.systemTemp.path}/partidas/aluno').createSync(recursive: true);
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Começar'));
    await tester.pumpAndSettle();
    expect(tester.widget<KingBackdrop>(find.byType(KingBackdrop)).show, isTrue);
    await tester.tap(find.text('Não sei, mostrar'));
    // A revisão é gravada em disco antes de a resposta aparecer: alterna o relógio real e o falso.
    for (var i = 0; i < 20 && find.text('Próxima').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(tester.widget<KingBackdrop>(find.byType(KingBackdrop)).show, isFalse);
    expect(tester.widget<KingFace>(find.byType(KingFace)).mood, Mood.waiting);
    expect(tester.takeException(), isNull);
  });

  test('a reação ao erro: novo surpreende, repetido desconfia', () {
    final first = played(1, true), second = played(2, true);
    final insights = Insights([second, first]);
    expect(moodFor(insights, first, first.moves.first), Mood.surprised);
    expect(moodFor(insights, second, second.moves.first), Mood.suspicious);
  });
}
