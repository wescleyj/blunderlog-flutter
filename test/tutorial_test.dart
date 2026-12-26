import 'dart:io';

import 'package:blunderlog/core/library.dart';
import 'package:blunderlog/main.dart';
import 'package:blunderlog/ui/tutorial.dart';
import 'package:chessground/chessground.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory directory;
  late File seen;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('tutorial');
    seen = File('${directory.path}/tutorial_visto');
  });

  Future<Library> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final library = Library(directory, startEngine: () => throw StateError('sem motor'))
      ..username = 'aluno'
      ..lastSync = DateTime.now().toUtc();
    await tester.pumpWidget(BlunderlogApp(library, tutorial: seen));
    await tester.pumpAndSettle();
    return library;
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  /// A meta é gravada em disco: dá tempo ao relógio de verdade.
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
  }

  Future<void> square(WidgetTester tester, String name) async {
    final board = tester.getRect(find.byType(Chessboard));
    final size = board.width / 8;
    final file = name.codeUnitAt(0) - 'a'.codeUnitAt(0), rank = int.parse(name[1]);
    await tester.tapAt(board.topLeft + Offset((file + 0.5) * size, (8 - rank + 0.5) * size));
    await tester.pumpAndSettle();
  }

  Future<void> lessonAndTip(WidgetTester tester) async {
    expect(find.text('Próximo').hitTestable(), findsNothing);
    await tap(tester, find.text('Peça pendurada'));
    await tap(tester, find.text('Como evitar'));
    await tap(tester, find.text('Próximo'));
    // O "i" só conta depois de fechar a dica que abriu sozinha.
    await tap(tester, find.byTooltip('Dicas'));
    expect(find.text('Próximo').hitTestable(), findsNothing);
    await tap(tester, find.byTooltip('Fechar a dica'));
    await tap(tester, find.byTooltip('Dicas'));
    await tap(tester, find.text('Próximo'));
  }

  testWidgets('o caminho inteiro, tocando de verdade, termina na meta', (tester) async {
    final library = await open(tester);
    await lessonAndTip(tester);

    await tester.ensureVisible(find.byType(Chessboard));
    await tester.pumpAndSettle();
    await square(tester, 'd2');
    await square(tester, 'd4');
    expect(find.textContaining('Tente de novo'), findsOneWidget);
    expect(find.text('Próximo').hitTestable(), findsNothing);
    // Arrastando também vale, sem a tela rolar no lugar da peça.
    final board = tester.getRect(find.byType(Chessboard));
    final size = board.width / 8;
    await tester.dragFrom(board.topLeft + Offset(3.5 * size, 6.5 * size), Offset(0, -3 * size));
    await tester.pumpAndSettle();
    expect(find.textContaining('Boa!'), findsOneWidget);
    await tap(tester, find.text('Próximo'));

    await tap(tester, find.text('Padrões'));
    expect(find.textContaining('quando e onde você erra'), findsOneWidget);
    await tap(tester, find.text('Próximo'));

    await tap(tester, find.text('10'));
    await tap(tester, find.text('Começar'));
    await settle(tester);
    expect(find.byType(Tutorial), findsNothing);
    expect(library.streak.goal, 10);
    expect(library.streak.goalChosen, isTrue);
    expect(seen.existsSync(), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pular fecha em qualquer passo, fica a meta 3 e não volta', (tester) async {
    final library = await open(tester);
    await tap(tester, find.text('Peça pendurada'));
    await tap(tester, find.text('Como evitar'));
    await tap(tester, find.text('Próximo'));
    await tap(tester, find.text('Pular tutorial'));
    await settle(tester);
    expect(find.byType(Tutorial), findsNothing);
    expect(library.streak.goal, 3);
    expect(library.streak.goalChosen, isTrue);
    expect(find.textContaining('Meta: 3 por dia'), findsOneWidget);
    expect(seen.existsSync(), isTrue);

    await tester.pumpWidget(const SizedBox());
    await open(tester);
    expect(find.byType(Tutorial), findsNothing);
  });

  testWidgets('o gesto de voltar retorna um passo', (tester) async {
    await open(tester);
    await tap(tester, find.text('Peça pendurada'));
    await tap(tester, find.text('Como evitar'));
    await tap(tester, find.text('Próximo'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.textContaining('Toque neste'), findsOneWidget);
    // No primeiro passo, voltar é o mesmo que pular.
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(Tutorial), findsNothing);
  });

  testWidgets('dá para rever pelas Configurações sem mudar a meta ao pular', (tester) async {
    seen.createSync();
    final library = await open(tester);
    await tester.runAsync(() => library.streak.setGoal(15));
    await tap(tester, find.byTooltip('Configurações'));
    await tester.scrollUntilVisible(
      find.text('Rever o tutorial'),
      200,
      scrollable: find
          .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
          .first,
    );
    await tap(tester, find.text('Rever o tutorial'));
    expect(find.byType(Tutorial), findsOneWidget);
    await tap(tester, find.text('Pular tutorial'));
    await settle(tester);
    expect(library.streak.goal, 15);
    expect(find.text('Rever o tutorial'), findsOneWidget);
  });

  testWidgets('cabe num celular pequeno com a letra grande', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester);
    await lessonAndTip(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Pular tutorial').hitTestable(), findsOneWidget);
    await tester.ensureVisible(find.byType(Chessboard));
    await tester.pumpAndSettle();
    await square(tester, 'd2');
    await square(tester, 'd5');
    await tap(tester, find.text('Próximo'));
    await tap(tester, find.text('Partidas'));
    await tap(tester, find.text('Próximo'));
    await tap(tester, find.text('20'));
    expect(tester.takeException(), isNull);
  });
}
