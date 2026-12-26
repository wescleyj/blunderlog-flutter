import 'dart:convert';
import 'dart:io';

import 'package:blunderlog/core/board.dart';
import 'package:blunderlog/core/insights.dart';
import 'package:blunderlog/core/l10n.dart';
import 'package:blunderlog/core/lessons.dart';
import 'package:blunderlog/core/library.dart';
import 'package:blunderlog/core/openings.dart';
import 'package:blunderlog/core/streak.dart';
import 'package:blunderlog/core/update.dart';
import 'package:blunderlog/main.dart';
import 'package:blunderlog/ui/tutorial.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/data.dart';

/// Letras e palavras que só o português tem: nenhuma pode aparecer na tela em inglês.
final _portuguese = RegExp(
  r'[ãõçáéíóúâêô]|\b(você|partidas?|lances?|erros?|meta|treinar|dicas|peça|brancas|pretas|'
  r'rei|hoje|dias?)\b',
  caseSensitive: false,
);

/// Todo texto da tela, inclusive o que só o leitor de tela e o toque longo mostram.
List<String> _texts(WidgetTester tester) => [
  for (final w in tester.allWidgets)
    ?switch (w) {
      RichText() => w.text.toPlainText(),
      Tooltip() => w.message,
      Semantics() => w.properties.label,
      _ => null,
    },
];

void _noPortuguese(WidgetTester tester, String where) {
  final found = [
    for (final text in _texts(tester))
      // O nome do idioma fica escrito nele mesmo, de propósito; "López" é o nome da abertura.
      if (_portuguese.hasMatch(text.replaceAll('Português', '').replaceAll('Idioma', ''))) text,
  ];
  expect(found, isEmpty, reason: where);
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Directory _temp() {
  final directory = Directory.systemTemp.createTempSync();
  addTearDown(() => directory.deleteSync(recursive: true));
  return directory;
}

Library _library(Directory directory) =>
    Library(directory, startEngine: () => throw StateError('sem motor'));

void main() {
  test('quem chega começa em inglês; quem já usava continua em português', () async {
    english = true; // como o app nasce
    await _library(_temp()).load();
    expect(english, isTrue);

    final old = _temp();
    File('${old.path}/conta.json').writeAsStringSync(jsonEncode({'username': 'aluno'}));
    await _library(old).load();
    expect(english, isFalse);
  });

  test('a escolha é lembrada na abertura seguinte', () async {
    final directory = _temp();
    final library = _library(directory);
    await library.load();
    for (final chosen in [true, false]) {
      await library.setEnglish(chosen);
      english = !chosen;
      await _library(directory).load();
      expect(english, chosen);
    }
  });

  test('lições, lances, aberturas e rei saem no idioma escolhido', () {
    final move = played(1, true).moves.firstWhere((m) => m.isError);
    final kinds = lessons.keys.toSet();
    final portuguese = steps(move).map((s) => s.text).toList();
    english = true;
    expect(lessons.keys.toSet(), kinds, reason: 'as duas listas têm os mesmos tipos');
    for (final lesson in lessons.values) {
      expect(lesson.todo, hasLength(3));
      final all = [lesson.title, lesson.what, lesson.avoid, ...lesson.todo, lesson.question];
      expect(all.where(_portuguese.hasMatch), isEmpty);
    }
    final texts = steps(move).map((s) => s.text).toList();
    expect(texts, hasLength(portuguese.length));
    expect(texts.where(_portuguese.hasMatch), isEmpty);
    final start = fromFen('rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1');
    expect(describe(start, parseUci(start, 'g1f3')!), 'knight to f3 (Nf3)');
    expect(noun('queen', 'seu'), 'your queen');
    expect(openingName('Defesa Siciliana'), 'Sicilian Defense');
    expect(openingName('Gambito da Dama'), "Queen's Gambit");
    expect(openingName('Larsens Opening'), 'Larsens Opening');

    final state = Streak().timeline(DateTime(2026, 12, 26, 15)).first;
    expect(state['title'], 'Review today?');
    expect(state['smallSubtitle'], '0 of 3 today');
    english = false;
    expect(openingName('Defesa Siciliana'), 'Defesa Siciliana');
  });

  test('as novidades da versão vêm no idioma escolhido', () {
    const body = '- Agora em inglês\n\n## English\n\n* Now in English\n';
    expect(noteLines(body), ['Agora em inglês']);
    english = true;
    expect(noteLines(body), ['Now in English']);
    expect(noteLines('- só em português'), ['só em português']);
  });

  test('em português, as aberturas menos comuns também saem traduzidas', () {
    expect(openingName('Owens Defense'), 'Defesa Owen');
    expect(openingName('Englund Gambit'), 'Gambito Englund');
    english = true;
    expect(openingName('Owens Defense'), 'Owens Defense');
  });

  testWidgets('os textos do próprio Flutter seguem o idioma do app', (tester) async {
    _phone(tester);
    await tester.pumpWidget(BlunderlogApp(_library(_temp())));
    await tester.pumpAndSettle();
    String paste() =>
        MaterialLocalizations.of(tester.element(find.byType(TextField).first)).pasteButtonLabel;
    expect(paste(), 'Colar');
    await tester.tap(find.text('🇺🇸 English'));
    await tester.pumpAndSettle();
    expect(paste(), 'Paste');
  });

  testWidgets('a primeira tela pergunta o idioma, com bandeira, e troca na hora', (tester) async {
    _phone(tester);
    english = true;
    await tester.pumpWidget(BlunderlogApp(_library(_temp())));
    await tester.pumpAndSettle();
    expect(find.text('🇺🇸 English'), findsOneWidget);
    expect(find.text('Import games'), findsOneWidget);
    _noPortuguese(tester, 'entrada');

    await tester.tap(find.text('🇧🇷 Português'));
    await tester.pumpAndSettle();
    expect(find.text('Importar partidas'), findsOneWidget);
    await tester.tap(find.text('🇺🇸 English'));
    await tester.pumpAndSettle();
    expect(find.text('Import games'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('em inglês, nenhuma tela mostra português', (tester) async {
    _phone(tester);
    english = true;
    final library = _library(_temp())
      ..username = 'aluno'
      ..lastSync = DateTime.now().toUtc();
    for (final n in [1, 2]) {
      library.addForTest(played(n, true));
    }
    await tester.pumpWidget(BlunderlogApp(library));
    await tester.pumpAndSettle();
    _noPortuguese(tester, 'lições');

    await tester.tap(find.text('Free material missed'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('How to avoid it'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('How to avoid it'));
    await tester.pumpAndSettle();
    _noPortuguese(tester, 'dica');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    _noPortuguese(tester, 'lição');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();
    _noPortuguese(tester, 'flashcards');
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    _noPortuguese(tester, 'pergunta');
    await tester.tap(find.text("I don't know, show me"));
    await tester.pumpAndSettle();
    _noPortuguese(tester, 'resposta');

    for (final tab in ['Patterns', 'Latest', 'Games']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      _noPortuguese(tester, tab);
    }

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    _noPortuguese(tester, 'configurações');
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -350));
      await tester.pumpAndSettle();
      _noPortuguese(tester, 'configurações, abaixo');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('trocar o idioma nas Configurações refaz a tela de baixo', (tester) async {
    _phone(tester);
    final library = _library(_temp())
      ..username = 'aluno'
      ..lastSync = DateTime.now().toUtc();
    library.addForTest(played(1, true));
    await tester.pumpWidget(BlunderlogApp(library));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Última'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Configurações'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('🇺🇸 English'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('🇺🇸 English'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('🇺🇸 English'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Latest game'), findsOneWidget);
    expect(find.textContaining('Loss against'), findsOneWidget);
    _noPortuguese(tester, 'última, depois da troca');
    expect(tester.takeException(), isNull);
  });

  testWidgets('o tutorial inteiro em inglês', (tester) async {
    _phone(tester);
    english = true;
    await tester.pumpWidget(const MaterialApp(home: Tutorial(goal: 3)));
    await tester.pumpAndSettle();
    _noPortuguese(tester, 'passo 1');
    await tester.tap(find.text('Hanging piece'));
    await tester.pumpAndSettle();
    _noPortuguese(tester, 'passo 1 aberto');
    await tester.ensureVisible(find.text('How to avoid it'));
    await tester.tap(find.text('How to avoid it'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    _noPortuguese(tester, 'passo 2');
    await tester.tap(find.byTooltip('Close the tip'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tips'));
    await tester.pumpAndSettle();
    _noPortuguese(tester, 'passo 2 feito');
    expect(tester.takeException(), isNull);
  });
}
