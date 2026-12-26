import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:blunderlog/core/chesscom.dart';
import 'package:blunderlog/core/engine.dart';
import 'package:blunderlog/core/library.dart';
import 'package:blunderlog/core/models.dart';
import 'package:dartchess/dartchess.dart' show Chess;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/data.dart';
import 'support/process_engine.dart';

/// Com STOCKFISH=/caminho no ambiente, testa a análise de verdade.
final stockfish = Platform.environment['STOCKFISH'];

ChessCom api([List<Map<String, dynamic>>? games]) => ChessCom(
  MockClient((request) async {
    final path = request.url.path;
    if (path.contains('ninguem')) return http.Response('', 404);
    if (path.endsWith('/archives')) {
      return http.Response(
        jsonEncode({
          'archives': ['https://api.chess.com/pub/player/aluno/games/2026/11'],
        }),
        200,
      );
    }
    return http.Response(
      jsonEncode({
        'games': games ?? [rawGame()],
      }),
      200,
    );
  }),
  Duration.zero,
);

/// Motor de mentira: responde na hora, sempre posição igual.
class QuietChannel implements UciChannel {
  final _lines = StreamController<String>.broadcast();
  bool closed = false;

  final sent = <String>[];

  @override
  void send(String line) => scheduleMicrotask(() {
    sent.add(line);
    if (line == 'uci') _lines.add('uciok');
    if (line == 'isready') _lines.add('readyok');
    if (line.startsWith('go')) {
      _lines.add('info depth 1 score cp 0');
      _lines.add('bestmove 0000');
    }
  });

  @override
  Stream<String> get lines => _lines.stream;
  @override
  Future<void> close() async => closed = true;
}

void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('blunderlog'));
  tearDown(() => folder.deleteSync(recursive: true));

  Library library() =>
      Library(folder, chessCom: api(), startEngine: () => ProcessChannel.start(stockfish!));

  test(
    'importa, analisa, grava e reabre',
    () async {
      final first = library();
      await first.load();
      await first.sync('Aluno');
      expect(first.syncError, '');
      expect(first.engineError, '');
      final game = first.games.single;
      expect((game.status, game.deep), (GameStatus.done, true));
      expect(game.moves, hasLength(7));
      expect(game.moves.where((m) => m.isError), isNotEmpty);
      expect(first.insights.ranking(), isNotEmpty);

      final again = library();
      await again.load();
      expect(again.username, 'aluno');
      expect(again.games.single.moves, hasLength(7));
      await again.sync();
      expect(again.games, hasLength(1));
    },
    timeout: const Timeout(Duration(minutes: 5)),
    skip: stockfish == null ? 'precisa de STOCKFISH' : false,
  );

  test('usuário que não existe não apaga o que havia', () async {
    final first = Library(
      folder,
      chessCom: api(),
      startEngine: () => throw StateError('sem motor'),
    );
    await first.load();
    await first.sync('aluno');
    expect(first.games, hasLength(1));
    expect(first.engineError, isNotEmpty);
    await first.sync('ninguem');
    expect(first.syncError, contains('não encontrou'));
    expect((first.username, first.games.length), ('aluno', 1));
    for (final wrong in ['', '../x', 'a b', 'x' * 200]) {
      await first.sync(wrong == '' ? '  ' : wrong);
      expect(first.syncError, isNotEmpty);
    }
  });

  test('cada conta guarda as suas partidas, e a versão antiga é migrada', () async {
    final old = Directory('${folder.path}/partidas')..createSync();
    File('${old.path}/antiga.json').writeAsStringSync(jsonEncode(played(1, true).toJson()));
    File('${folder.path}/conta.json')
        .writeAsStringSync(jsonEncode({'username': 'aluno', 'lastSync': '2026-11-01T00:00:00Z'}));
    Library open() => Library(folder, chessCom: api([]), startEngine: () => throw StateError(''));
    final first = open();
    await first.load();
    expect(first.games, hasLength(1));
    await first.sync('outra');
    expect((first.username, first.games.length), ('outra', 0));
    await first.sync('aluno');
    expect(first.games, hasLength(1));
    final again = open();
    await again.load();
    expect((again.username, again.games.length), ('aluno', 1));
  });

  test('um arquivo estragado não impede o app de abrir', () async {
    Directory('${folder.path}/partidas').createSync();
    File('${folder.path}/partidas/x.json').writeAsStringSync('{');
    File('${folder.path}/conta.json').writeAsStringSync('lixo');
    final opened = library();
    await opened.load();
    expect(opened.games, isEmpty);
  });

  test('só as 30 mais recentes entram na análise; as antigas, quando pedidas', () async {
    final folder = Directory.systemTemp.createTempSync('blunderlog');
    addTearDown(() => folder.deleteSync(recursive: true));
    final library = Library(folder, startEngine: () => throw StateError('sem motor'));
    await library.load();
    for (var n = 0; n < 45; n++) {
      library.addForTest(
        Game.fromJson({
          ...played(n, true).toJson(),
          'status': 'pending',
          'playedAt': DateTime.utc(2026, 1, 1).add(Duration(days: n)).toIso8601String(),
        }),
      );
    }
    final oldest = library.games.last.id;
    expect((library.waiting, library.older), (30, 15));
    expect(library.queued(oldest), isFalse);
    await library.analyseGame(oldest);
    expect((library.waiting, library.queued(oldest)), (31, true));
    library.username = 'aluno';
    Directory('${folder.path}/partidas/aluno').createSync(recursive: true);
    await library.analyseOlder();
    expect((library.window, library.older), (60, 0));
  });

  test('a passada funda aparece como trabalho, e o motor desliga no fim', () async {
    final channel = QuietChannel();
    final library = Library(
      folder,
      startEngine: () async {
        final engine = Engine(channel);
        await engine.start();
        return engine;
      },
    );
    await library.load();
    library.username = 'aluno';
    Directory('${folder.path}/partidas/aluno').createSync(recursive: true);
    library.addForTest(
      Game.fromJson({...played(1, false).toJson(), 'status': 'pending', 'deep': false}),
    );
    final seen = <(int, bool)>{};
    library.addListener(() {
      if (library.analysing) seen.add((library.waiting, library.deepening));
    });
    await library.analyse();
    expect(seen, containsAll([(1, false), (0, true)]));
    expect((library.analysing, library.deepening, library.finished), (false, false, true));
    expect(channel.closed, isTrue);
  });

  test('modo econômico usa metade dos núcleos e é lembrado', () async {
    final channel = QuietChannel();
    Library open() => Library(
      folder,
      startEngine: () async {
        final engine = Engine(channel);
        await engine.start(threads: 4);
        return engine;
      },
    );
    final library = open();
    await library.load();
    await library.setEconomy(true);
    await library.evaluate(Chess.initial);
    while (library.analysing) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(channel.sent, isNot(contains('setoption name Threads value 2')));
    library.username = 'aluno';
    Directory('${folder.path}/partidas/aluno').createSync(recursive: true);
    library.addForTest(
      Game.fromJson({...played(1, false).toJson(), 'status': 'pending', 'deep': false}),
    );
    await library.analyse();
    expect(channel.sent, contains('setoption name Threads value 2'));
    final again = open();
    await again.load();
    expect(again.economy, isTrue);
  });

  test('partida desconsiderada sai das lições, fica marcada e dá para voltar', () async {
    final folder = Directory.systemTemp.createTempSync('blunderlog');
    addTearDown(() => folder.deleteSync(recursive: true));
    final library = Library(folder, startEngine: () => throw StateError('sem motor'));
    await library.load();
    library.username = 'aluno';
    Directory('${folder.path}/partidas/aluno').createSync(recursive: true);
    final game = played(1, true);
    library.addForTest(game);
    expect(library.insights.ranking(), isNotEmpty);
    await library.setIgnored(game.id, true);
    expect(library.insights.ranking(), isEmpty);
    expect(library.games.single.ignored, isTrue);
    expect(Game.fromJson(library.games.single.toJson()).ignored, isTrue);
    await library.setIgnored(game.id, false);
    expect(library.insights.ranking(), isNotEmpty);
  });
}
