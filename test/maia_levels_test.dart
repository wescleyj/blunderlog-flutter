import 'dart:io';

import 'package:blunderlog/core/l10n.dart';
import 'package:blunderlog/core/library.dart';
import 'package:blunderlog/core/maia_levels.dart';
import 'package:blunderlog/core/models.dart';
import 'package:blunderlog/ui/maia_dialog.dart';
import 'package:dartchess/dartchess.dart' show Chess;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/data.dart';

Game rated(int n, int rating, {String timeClass = 'blitz'}) => Game.fromJson({
  ...played(n, false).toJson(),
  'id': 'r$n',
  'color': 'white',
  'timeClass': timeClass,
  'pgn': '[WhiteElo "$rating"]\n[BlackElo "3000"]\n\n1. e4 e5 *',
});

void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('maia'));
  tearDown(() => folder.deleteSync(recursive: true));

  final bundled = File('assets/maia-1100.pb.gz').readAsBytesSync();
  MaiaNets nets(Future<http.Response> Function(http.Request) answer) => MaiaNets(
    Directory('${folder.path}/maia'),
    bundled: () async => bundled,
    client: MockClient(answer),
  );

  test('o rating do Chess.com é convertido para a escala do Lichess', () {
    expect(lichessScale(1100, 'blitz', fromLichess: false), 1490);
    expect(lichessScale(1340, 'rapid', fromLichess: false), 1490);
    expect(lichessScale(1340, 'rapid', fromLichess: true), 1340);
    expect(lichessScale(100, 'bullet', fromLichess: false), 1090);
    expect(lichessScale(1500, 'daily', fromLichess: false), isNull);
  });

  test('o nível é a mediana das últimas partidas, entre 1100 e 1900', () {
    List<Game> games(int rating, [int count = 10]) => [
      for (var i = 0; i < count; i++) rated(i, rating),
    ];
    expect(playerLevel(games(1100, 4)), isNull); // poucas partidas
    expect(playerLevel(games(250)), 1100);
    expect(playerLevel(games(1100)), 1400);
    expect(playerLevel(games(2800)), 1900);
    // Uma partida fora da curva não muda nada; o que passa das 10 últimas não conta.
    expect(playerLevel([rated(0, 2500), ...games(1100), ...games(2000, 30)]), 1400);
  });

  test('só guarda a rede que confere; a estragada volta para a do app', () async {
    final wrong = nets((_) async => http.Response('não é a rede', 200));
    await expectLater(wrong.download(1500), throwsA(isA<HttpException>()));
    expect(wrong.has(1500), isFalse);
    await expectLater(
      nets((_) async => http.Response.bytes(List.filled(4000000, 0), 200)).download(1500),
      throwsA(isA<HttpException>()),
    );
    final file = File('${folder.path}/maia/maia-1500.pb.gz')
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    final chances = await wrong.forLevel(1500)([Chess.initial]);
    expect(chances['e2e4'], greaterThan(0.5)); // a 1100
    expect(file.existsSync(), isFalse);
  });

  test('pergunta só em nível novo, não repete, e a falha mantém a rede atual', () async {
    var asked = <Uri>[];
    Library open() => Library(
      folder,
      startEngine: () => throw StateError('sem motor'),
      nets: nets((request) async {
        asked.add(request.url);
        return http.Response('', 404);
      }),
    );
    final library = open();
    await library.load();
    library.username = 'aluno';
    for (var i = 0; i < 10; i++) {
      library.addForTest(rated(i, 1100));
    }
    expect((library.maiaLevel, library.levelToOffer), (1100, 1400));
    await library.offered(1400);
    expect(library.levelToOffer, isNull);
    expect(await library.chooseLevel(1400), isFalse);
    expect(library.maiaLevel, 1100);
    expect(asked.single, maiaAddress(1400));
    // Cai e volta: nada de novo. Sobe de nível: pergunta.
    for (var i = 0; i < 10; i++) {
      library.addForTest(rated(i, 900));
    }
    expect(library.levelToOffer, isNull);
    for (var i = 0; i < 10; i++) {
      library.addForTest(rated(i, 1300));
    }
    expect(library.levelToOffer, 1600);
    final again = open();
    await again.load();
    again.username = 'aluno';
    for (var i = 0; i < 10; i++) {
      again.addForTest(rated(i, 1100));
    }
    expect(again.levelToOffer, isNull);
  });

  test('a rede escolhida é de cada conta', () async {
    File('${folder.path}/maia/maia-1700.pb.gz')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bundled);
    final library = Library(
      folder,
      startEngine: () => throw StateError('sem motor'),
      nets: nets((_) async => http.Response('', 404)),
    );
    await library.load();
    library.username = 'aluno';
    expect(await library.chooseLevel(1700), isTrue);
    expect(library.maiaLevel, 1700);
    library.username = 'outra';
    expect(library.maiaLevel, 1100);
  });

  testWidgets('a pergunta baixa a rede aceita e as Configurações mostram a falha', (tester) async {
    english = true;
    addTearDown(() => english = false);
    final library = Library(
      folder,
      startEngine: () => throw StateError('sem motor'),
      nets: nets((_) async => http.Response('', 404)),
    );
    library.username = 'aluno';
    File('${folder.path}/maia/maia-1400.pb.gz')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bundled);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: MaiaPicker(library))),
      ),
    );
    // O disco é de verdade: cada passo dele precisa de tempo fora do relógio do teste.
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    offerLevel(tester.element(find.byType(MaiaPicker)), library, 1400);
    await settle();
    expect(find.text('You reached a new level'), findsOneWidget);
    await tester.tap(find.text('Use 1400'));
    await settle();
    expect(library.maiaLevel, 1400);
    expect(find.text('Maia 1400 is now in use.'), findsOneWidget);

    await tester.tap(find.text('1800'));
    await settle();
    expect(library.maiaLevel, 1400);
    expect(find.textContaining("Couldn't download"), findsOneWidget);
  });
}
