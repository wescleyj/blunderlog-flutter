import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:blunderlog/core/analyzer.dart';
import 'package:blunderlog/core/engine.dart';
import 'package:blunderlog/core/maia.dart';
import 'package:dartchess/dartchess.dart' show Chess, Position, Setup;
import 'package:flutter_test/flutter_test.dart';

/// Responde a busca com várias linhas, como o Stockfish com MultiPV.
class TwoGoodMoves implements UciChannel {
  final _lines = StreamController<String>.broadcast();

  @override
  void send(String line) => scheduleMicrotask(() {
    if (line == 'uci') _lines.add('uciok');
    if (line == 'isready') _lines.add('readyok');
    if (line.startsWith('go')) {
      _lines.add('info depth 9 multipv 1 score cp 40 pv g1f3');
      _lines.add('info depth 9 multipv 2 score cp 30 pv e2e4');
      _lines.add('info depth 9 multipv 3 score cp -900 pv f2f3');
      _lines.add('bestmove g1f3');
    }
  });

  @override
  Stream<String> get lines => _lines.stream;
  @override
  Future<void> close() async {}
}

void main() {
  final maia = Maia.parse(File('assets/maia-1100.pb.gz').readAsBytesSync());

  // Números gerados com o lc0 0.31.2 (--policy-softmax-temp=1.0, um nó).
  test('a rede em Dart dá os mesmos números do Leela', () {
    final cases = jsonDecode(File('test/support/maia_reference.json').readAsStringSync()) as List;
    for (final item in cases) {
      var pos = item['start'] == null
          ? Chess.initial as Position
          : Chess.fromSetup(Setup.parseFen(item['start'] as String));
      final history = [pos];
      for (final san in item['moves'] as List) {
        pos = pos.playUnchecked(pos.parseSan(san as String)!);
        history.add(pos);
      }
      final mine = maia.policy(history);
      final theirs = (item['policy'] as Map).cast<String, num>();
      expect(mine.keys.toSet(), theirs.keys.toSet(), reason: pos.fen);
      for (final move in theirs.keys) {
        expect(mine[move], closeTo(theirs[move]!, 0.002), reason: '${pos.fen} $move');
      }
    }
  });

  test('a rede só é carregada quando a análise pede, e uma vez só', () async {
    var loads = 0;
    final human = lazyMaia(() async {
      loads++;
      return File('assets/maia-1100.pb.gz').readAsBytes();
    });
    expect(loads, 0);
    await Future.wait([
      human([Chess.initial]),
      human([Chess.initial]),
    ]);
    expect((await human([Chess.initial]))['e2e4'], greaterThan(0));
    expect(loads, 1);
  });

  test('entre os lances bons, ensina o que uma pessoa mais faria; o ruim nunca', () async {
    final engine = Engine(TwoGoodMoves());
    await engine.start();
    final best = (await engine.candidates(Chess.initial, 1, 3)).first;
    Future<String> taught(Human human) async =>
        (await recommend(engine, Chess.initial, best, 1, 'a2a3', human: human)).line.first;
    expect(await taught(maiaHuman(maia)), 'e2e4'); // roda em outro isolate
    expect(await taught((_) async => {'g1f3': 0.6, 'e2e4': 0.1, 'f2f3': 0.3}), 'g1f3');
    expect(await taught((_) async => {'f2f3': 1.0}), 'g1f3');
    expect(await taught((_) async => throw StateError('sem memória')), isNot('f2f3'));
  });
}
