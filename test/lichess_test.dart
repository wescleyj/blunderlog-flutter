import 'dart:convert';
import 'dart:io';

import 'package:blunderlog/core/chesscom.dart';
import 'package:blunderlog/core/engine.dart';
import 'package:blunderlog/core/library.dart';
import 'package:blunderlog/core/lichess.dart';
import 'package:blunderlog/core/openings.dart';
import 'package:blunderlog/core/pgn.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/data.dart';

const lichessPgn = '''[Event "rated blitz game"]
[White "Aluno"]
[Black "rival"]
[Termination "Normal"]

1. e4 { [%clk 0:03:00] } 1... c6 { [%clk 0:03:00] } 2. d4 { [%clk 0:02:58] } 2... d5 { [%clk 0:02:57] } 1-0
''';

Map<String, dynamic> lichessGame([Map<String, dynamic> changes = const {}]) => {
  'id': 'abcd1234',
  'variant': 'standard',
  'speed': 'blitz',
  'source': 'pool',
  'status': 'resign',
  'lastMoveAt': start.millisecondsSinceEpoch,
  'players': {
    'white': {
      'user': {'name': 'Aluno', 'id': 'aluno'},
    },
    'black': {
      'user': {'name': 'rival', 'id': 'rival'},
    },
  },
  'winner': 'white',
  'opening': {'name': 'Caro-Kann Defense: Advance Variation'},
  'clock': {'initial': 180, 'increment': 2},
  'pgn': lichessPgn,
  ...changes,
};

String lines(List<Map<String, dynamic>> games) => games.map(jsonEncode).join('\n');

Lichess lichess([List<Map<String, dynamic>>? games, List<Uri>? asked]) => Lichess(
  MockClient((request) async {
    asked?.add(request.url);
    if (request.url.path.endsWith('/ninguem')) return http.Response('', 404);
    return http.Response(lines(games ?? [lichessGame()]), 200);
  }),
);

/// Uma partida do Chess.com por hora indicada.
ChessCom chessCom(List<int> hours) => ChessCom(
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
        'games': [
          for (final h in hours)
            rawGame({
              'uuid': 'c$h',
              'end_time': start.add(Duration(hours: h)).millisecondsSinceEpoch ~/ 1000,
            }),
        ],
      }),
      200,
    );
  }),
  Duration.zero,
);

void main() {
  test('uma partida do Lichess vira o mesmo formato do Chess.com', () {
    final game = normalizeLichess(lichessGame(), 'ALUNO')!;
    expect(game.id, 'lichess:abcd1234');
    expect((game.fromLichess, game.site), (true, 'Lichess'));
    expect((game.color, game.result, game.opponent), ('white', 'win', 'rival'));
    expect((game.baseSeconds, game.increment, game.timeClass), (180, 2, 'blitz'));
    expect((game.url, game.opening), ('https://lichess.org/abcd1234', 'Defesa Caro-Kann'));
    expect(game.playedAt, start);
    expect(game.pgn, contains('[Termination "resignation"]'));
    final moves = readMoves(game.pgn, game.baseSeconds, game.increment);
    expect((moves.length, moves[2].clockBefore, moves[2].secondsSpent), (4, 180.0, 4.0));
  });

  test('de pretas, empate, adversário anônimo e sem relógio', () {
    final game = normalizeLichess(
      lichessGame({
        'winner': null,
        'status': 'stalemate',
        'clock': null,
        'players': {
          'white': <String, dynamic>{},
          'black': {
            'user': {'name': 'Aluno', 'id': 'aluno'},
          },
        },
      }),
      'aluno',
    )!;
    expect((game.color, game.result, game.opponent), ('black', 'draw', 'Anônimo'));
    expect((game.baseSeconds, game.url), (null, 'https://lichess.org/abcd1234/black'));
  });

  test('fica de fora o que não é partida comum entre pessoas', () {
    for (final changes in <Map<String, dynamic>>[
      {'variant': 'chess960'},
      {'source': 'import'},
      {'status': 'aborted'},
      {'status': 'started'},
      {'id': '../../x'},
      {'pgn': 'x' * 100001},
      {'pgn': null},
      {'lastMoveAt': 'ontem'},
      {'players': 'nada'},
      {
        'players': {
          'white': {
            'user': {'name': 'Aluno'},
          },
          'black': {'aiLevel': 3},
        },
      },
    ]) {
      expect(normalizeLichess(lichessGame(changes), 'aluno'), isNull, reason: '$changes');
    }
    expect(normalizeLichess(lichessGame(), 'outra_pessoa'), isNull);
    expect(normalizeLichess([], 'aluno'), isNull);
  });

  test('a mesma abertura tem o mesmo nome nos dois sites', () {
    for (final (name, slug) in const [
      ("Queen's Gambit Declined: Exchange", 'Queens-Gambit-Declined-3.Nc3'),
      ("King's Gambit Accepted", 'Kings-Gambit-Accepted'),
      ('Ruy Lopez: Berlin Defense', 'Ruy-Lopez-Opening-3...Nf6'),
      ('Nimzo-Indian Defense', 'Nimzo-Indian-Defense'),
      ('Italian Game: Giuoco Piano', 'Italian-Game-Giuoco-Piano'),
      ("Alekhine's Defense", 'Alekhines-Defense'),
    ]) {
      expect(familyFromName(name), familyFromUrl('x/openings/$slug'), reason: name);
    }
    expect(familyFromName('Grünfeld Defense'), 'Defesa Grünfeld');
    expect(familyFromName("Queen's Pawn Game: London System"), 'Sistema Londres');
    expect(familyFromName('?'), '');
    expect(familyFromName(''), '');
  });

  test('pede só o que precisa e explica as falhas', () async {
    final asked = <Uri>[];
    await lichess(null, asked).games('Aluno', limit: 5, since: start);
    expect(asked.single.host, 'lichess.org');
    expect(asked.single.path, '/api/games/user/aluno');
    expect(asked.single.queryParameters, {
      'max': '5',
      'pgnInJson': 'true',
      'clocks': 'true',
      'opening': 'true',
      'since': '${start.millisecondsSinceEpoch}',
    });
    Future<String> failure(int status, String body) async {
      final api = Lichess(MockClient((_) async => http.Response(body, status)));
      try {
        await api.games('aluno');
        return '';
      } on SiteError catch (error) {
        return error.message;
      }
    }

    expect(await failure(404, ''), contains('não encontrou'));
    expect(await failure(429, ''), contains('um minuto'));
    expect(await failure(500, ''), contains('500'));
    expect(await failure(200, '<html>'), contains('não entendi'));
    expect(await failure(200, ''), '');
    // Uma linha estragada não derruba as outras.
    final mixed = Lichess(
      MockClient((_) async => http.Response('{lixo\n${jsonEncode(lichessGame())}\n\n', 200)),
    );
    expect(await mixed.games('aluno'), hasLength(1));
  });

  group('duas contas', () {
    late Directory folder;
    setUp(() => folder = Directory.systemTemp.createTempSync('blunderlog'));
    tearDown(() => folder.deleteSync(recursive: true));

    // Sem motor: aqui só importa o que entra e onde fica.
    Library library({ChessCom? chess, Lichess? other}) => Library(
      folder,
      chessCom: chess ?? chessCom([1, 3]),
      lichessApi:
          other ??
          lichess([
            lichessGame({'lastMoveAt': start.add(const Duration(hours: 2)).millisecondsSinceEpoch}),
          ]),
      startEngine: () async => throw EngineError('sem motor'),
    );
    String ids(Library l) => [for (final g in l.games) g.id].join(' ');
    const all = 'c3 lichess:abcd1234 c1';

    test('junta os dois sites por data, grava separado e reabre', () async {
      final first = library();
      await first.load();
      await first.sync('Aluno', 'Aluno');
      expect(first.syncError, '');
      expect(ids(first), all);
      expect(Directory('${folder.path}/partidas/aluno').listSync(), hasLength(2));
      expect(Directory('${folder.path}/partidas/lichess~aluno').listSync(), hasLength(1));
      final again = library();
      await again.load();
      expect((again.username, again.lichess, ids(again)), ('aluno', 'aluno', all));
      expect(again.lastSync, isNotNull);
    });

    test('só o Lichess também vale, e ligar o outro depois não perde os cartões', () async {
      final first = library();
      await first.load();
      await first.sync('', 'aluno');
      expect((first.username, first.linked, ids(first)), ('', true, 'lichess:abcd1234'));
      await first.review('posicao', true);
      await first.sync('aluno');
      expect((first.lichess, ids(first)), ('aluno', all));
      expect(first.schedule.keys.single, 'posicao');
    });

    test('a janela é uma só, com as mais recentes dos dois', () async {
      final many = library(chess: chessCom([for (var h = 0; h < 40; h++) h * 2]));
      await many.load();
      await many.sync('aluno', 'aluno');
      expect((many.games.length, many.scopeSize, many.older), (41, 30, 11));
      expect(many.queued('lichess:abcd1234'), isFalse); // é antiga: hora 2
      await many.setWindow(50);
      expect((many.scopeSize, many.older, many.queued('lichess:abcd1234')), (41, 0, true));
      await many.setWindow(5000);
      expect(many.window, maxWindow);
      final again = library();
      await again.load();
      expect(again.window, maxWindow);
    });

    test('a janela gravada pela versão anterior continua valendo', () async {
      File('${folder.path}/conta.json')
          .writeAsStringSync('{"username":"aluno","windows":{"aluno":60}}');
      final old = library();
      await old.load();
      expect(old.window, 60);
    });

    test('um nome errado não toma o lugar do outro nem segura o outro site', () async {
      final first = library();
      await first.load();
      await first.sync('ninguem', '');
      expect(first.linked, isFalse);
      expect(first.syncError, contains('Chess.com não encontrou'));
      await first.sync('aluno', 'ninguem');
      expect((first.username, first.lichess, ids(first)), ('aluno', '', 'c3 c1'));
      expect(first.syncError, contains('Lichess não encontrou'));
      // Tirar o Chess.com e errar o Lichess não pode deixar sem conta.
      await first.sync('', 'ninguem');
      expect((first.username, ids(first)), ('aluno', 'c3 c1'));
      for (final wrong in [('', ''), ('a b', 'aluno'), ('aluno', '../x')]) {
        await first.sync(wrong.$1, wrong.$2);
        expect(first.syncError, isNotEmpty, reason: '$wrong');
        expect((first.username, first.lichess), ('aluno', ''));
      }
    });

    test('desligar um site tira as partidas dele sem apagar', () async {
      final first = library();
      await first.load();
      await first.sync('aluno', 'aluno');
      await first.sync(null, '');
      expect((first.lichess, ids(first)), ('', 'c3 c1'));
      await first.sync(null, 'aluno');
      expect(ids(first), all);
    });
  });
}
