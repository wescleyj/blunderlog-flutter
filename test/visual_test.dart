import 'dart:io';
import 'dart:math' as math;

import 'package:blunderlog/core/library.dart';
import 'package:blunderlog/main.dart';
import 'package:blunderlog/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Razão de contraste da WCAG.
double ratio(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  test('as letras se leem sobre os fundos: 4,5:1 no normal e 7:1 no alto contraste', () {
    for (final (c, least) in [(Palette.normal, 4.5), (Palette.contrast, 7.0)]) {
      for (final back in [c.background, c.surface, c.raised]) {
        for (final ink in [c.text, c.muted, c.brand, c.good, c.warn, c.bad]) {
          expect(ratio(ink, back), greaterThanOrEqualTo(least), reason: '$ink sobre $back');
        }
      }
      expect(ratio(c.onBrand, c.brand), greaterThanOrEqualTo(least));
    }
  });

  testWidgets('o alto contraste vem desligado, liga nas Configurações e é lembrado', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final directory = Directory.systemTemp.createTempSync();
    addTearDown(() => directory.deleteSync(recursive: true));
    final library = Library(directory, startEngine: () => throw StateError('sem motor'))
      ..username = 'aluno'
      ..lastSync = DateTime.now().toUtc();
    await tester.pumpWidget(BlunderlogApp(library));
    await tester.pumpAndSettle();
    Palette colors() => tester.element(find.byType(Scaffold).last).colors;
    expect(colors(), Palette.normal);

    await tester.tap(find.byTooltip('Configurações'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alto contraste'));
    await tester.pumpAndSettle();
    expect(colors(), Palette.contrast);

    // A gravação usa o disco de verdade: alterna o relógio real e o falso até ela terminar.
    final saved = File('${directory.path}/conta.json');
    bool stored() => saved.existsSync() && saved.readAsStringSync().contains('"contrast":true');
    for (var i = 0; i < 50 && !stored(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(stored(), isTrue);
    expect(tester.takeException(), isNull);
  });
}
