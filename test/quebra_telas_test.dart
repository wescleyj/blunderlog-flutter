/// Tentativas de quebrar as telas: toques repetidos, sair no meio, virar o celular.
library;

import 'dart:io';

import 'package:blunderlog/core/chesscom.dart';
import 'package:blunderlog/core/king_widget.dart';
import 'package:blunderlog/core/library.dart';
import 'package:blunderlog/core/lichess.dart';
import 'package:blunderlog/core/models.dart';
import 'package:blunderlog/main.dart';
import 'package:chessground/chessground.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/data.dart';
import 'support/fake_engine.dart';

void main() {
  late Directory folder;
  setUp(() {
    folder = Directory.systemTemp.createTempSync('quebra');
    Directory('${folder.path}/partidas/aluno').createSync(recursive: true);
  });
  tearDown(() => folder.deleteSync(recursive: true));

  Future<Library> open(
    WidgetTester tester, {
    Size screen = const Size(360, 640),
    int games = 3,
    ChessCom? api,
  }) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final library = Library(
      folder,
      startEngine: FakeChannel.start,
      chessCom: api,
      lichessApi: Lichess(MockClient((_) async => http.Response('', 200))),
    );
    library.username = 'aluno';
    library.lastSync = DateTime.now().toUtc();
    for (var n = 0; n < games; n++) {
      library.addForTest(played(n, true));
    }
    await tester.pumpWidget(BlunderlogApp(library));
    await tester.pumpAndSettle();
    return library;
  }

  /// As gravações são de verdade: precisam de tempo fora do relógio falso.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('toque no widget com uma folha de Padrões aberta não estoura', (tester) async {
    await open(tester);
    await tester.tap(find.text('Padrões'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('juntando dados'));
    await tester.pumpAndSettle();
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      kingChannel.name,
      const StandardMethodCodec().encodeMethodCall(const MethodCall('open')),
      (_) {},
    );
    await tester.pump();
    // Virar o celular enquanto a folha ainda está descendo a desenha de novo.
    tester.view.physicalSize = const Size(640, 360);
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
  });

  testWidgets('dois toques numa partida abrem uma tela só', (tester) async {
    await open(tester);
    await tester.tap(find.text('Partidas'));
    await tester.pumpAndSettle();
    final row = find.text('rival').first;
    await tester.tap(row);
    await tester.tap(row, warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('dois toques nas configurações abrem uma tela só', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Configurações'));
    await tester.tap(find.byTooltip('Configurações'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('"Próxima" tocado duas vezes não pula cartão', (tester) async {
    final library = await open(tester);
    // Três posições diferentes, para haver três cartões.
    for (var n = 0; n < 3; n++) {
      final json = played(n, true).toJson();
      (json['moves'] as List).first['fen'] =
          '${['4k3', '5k2', '6k1'][n]}/8/8/3r4/8/8/3Q4/4K3 w - - 0 1';
      library.addForTest(Game.fromJson(json));
    }
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Começar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Não sei, mostrar'));
    // A resposta grava no disco: numa máquina carregada passa do tempo fixo de [settle].
    for (var i = 0; i < 20 && find.text('Próxima').evaluate().isEmpty; i++) {
      await settle(tester);
    }
    await tester.tap(find.text('Próxima'));
    await tester.tap(find.text('Próxima'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('2 de 3'), findsNothing);
    expect(find.textContaining('2 de 3'), findsOneWidget);
  });

  testWidgets('sair das configurações no meio da troca de conta', (tester) async {
    final api = ChessCom(
      MockClient((request) async {
        await Future<void>.delayed(const Duration(seconds: 2));
        return http.Response('{"archives": []}', 200);
      }),
      Duration.zero,
    );
    final library = await open(tester, api: api);
    await tester.tap(find.byTooltip('Configurações'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'outro');
    await tester.tap(find.text('Salvar contas'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    for (var i = 0; i < 60; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(seconds: 1));
    }
    expect(tester.takeException(), isNull);
    expect((library.username, library.importing), ('outro', false));
  });

  testWidgets('deitado, o flashcard continua com um tabuleiro jogável', (tester) async {
    await open(tester, screen: const Size(740, 360));
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Começar'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Começar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(Chessboard)).height, greaterThan(150));
  });

  testWidgets('deitado, o passo a passo mostra tabuleiro e botões juntos', (tester) async {
    await open(tester, screen: const Size(740, 360));
    await tester.tap(find.text('Última'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byType(StaticChessboard), 100);
    expect(tester.getSize(find.byType(StaticChessboard)).height, lessThan(260));
  });
}
