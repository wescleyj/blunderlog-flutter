/// Tentativas de quebrar o app: toques repetidos e simultâneos, sair no meio, virar a tela.
library;

import 'dart:io';

import 'package:blunderlog/core/library.dart';
import 'package:blunderlog/core/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/data.dart';
import 'support/fake_engine.dart';

void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('quebra'));
  tearDown(() => folder.deleteSync(recursive: true));

  Future<Library> filled() async {
    final library = Library(folder, startEngine: FakeChannel.start);
    library.username = 'aluno';
    await Directory('${folder.path}/partidas/aluno').create(recursive: true);
    for (var n = 0; n < 5; n++) {
      library.addForTest(played(n, true));
    }
    return library;
  }

  test('desconsiderar várias vezes seguidas não derruba nem estraga o arquivo', () async {
    final library = await filled();
    await Future.wait([for (var i = 0; i < 40; i++) library.setIgnored('g1', i.isEven)]);
    for (var i = 0; i < 3; i++) {
      await library.setIgnored('g1', true);
    }
    File('${folder.path}/conta.json').writeAsStringSync('{"username":"aluno"}');
    final again = Library(folder, startEngine: FakeChannel.start);
    await again.load();
    expect(again.game('g1')?.ignored, true);
  });

  test('pedir mais antigas várias vezes e revisar em rajada', () async {
    final library = await filled();
    await Future.wait([for (var i = 0; i < 20; i++) library.analyseOlder()]);
    await Future.wait([for (var i = 0; i < 20; i++) library.review('p$i', true)]);
    File('${folder.path}/conta.json').readAsStringSync();
    final again = Library(folder, startEngine: FakeChannel.start);
    await again.load();
    expect(again.schedule, hasLength(20));
  });

  // Travava: a análise funda cedia a vez para uma partida que a fila nunca ia pegar.
  test('desconsiderar uma partida nova ainda não analisada não prende a fila', () async {
    final library = await filled();
    final old = library.game('g0')!..deep = false;
    final pending = played(9, true)
      ..status = GameStatus.pending
      ..ignored = true;
    library.addForTest(pending);
    // Só as três mais recentes que contam recebem a análise funda.
    library.addForTest(old);
    for (final id in ['g3', 'g4']) {
      await library.setIgnored(id, true);
    }
    var turns = 0;
    library.addListener(() {
      if (++turns > 500) throw StateError('a fila não anda');
    });
    await library.analyse().timeout(const Duration(seconds: 20));
    expect(library.analysing, false);
    expect(library.games.where((g) => !g.ignored).every((g) => g.deep), true);
  });
}
