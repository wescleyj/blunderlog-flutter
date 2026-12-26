import 'dart:io';

import 'package:blunderlog/core/update.dart';
import 'package:blunderlog/ui/update_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final release = Release('9.0.0', Uri.parse('$releasesPage/download/v9.0.0/a.apk'), ['Novo']);

  test('"Depois" vale só para a mesma versão; sem rede não há aviso', () async {
    final folder = Directory.systemTemp.createTempSync('blunderlog');
    addTearDown(() => folder.deleteSync(recursive: true));
    final skipped = File('${folder.path}/versao_adiada');
    expect(await pendingUpdate(skipped, () async => release), same(release));
    skipped.writeAsStringSync('9.0.0');
    expect(await pendingUpdate(skipped, () async => release), isNull);
    skipped.writeAsStringSync('8.0.0');
    expect(await pendingUpdate(skipped, () async => release), same(release));
    expect(await pendingUpdate(skipped, () => throw const SocketException('sem rede')), isNull);
  });

  test('a nota vira poucas linhas', () {
    expect(noteLines('**Novidades**\r\n\r\n- Um.\r\n- **Dois**\r\n'), ['Um.', 'Dois']);
  });

  testWidgets('o aviso mostra a versão, as novidades e cabe com letra grande', (tester) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => offerUpdate(context, release, File('nunca')),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Versão 9.0.0 disponível'), findsOneWidget);
    expect(find.text('• Novo'), findsOneWidget);
    expect(find.text('Atualizar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
