import 'dart:io';

import 'package:blunderlog/core/engine.dart';
import 'package:blunderlog/core/insights.dart';
import 'package:blunderlog/core/library.dart';
import 'package:blunderlog/core/training.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;

import 'support/data.dart';
import 'support/process_engine.dart';

final stockfish = Platform.environment['STOCKFISH'];

void main() {
  final now = DateTime.utc(2026, 12, 1);

  test('posição nova entra na sessão; acertada sai até vencer; errada volta logo', () {
    final insights = Insights([played(1, true)]);
    final position = insights.games.single.moves.single.position;
    expect(buildSession(insights, {}, now).cards, hasLength(1));
    final right = {position: reschedule(null, true, now)};
    final later = buildSession(insights, right, now);
    expect((later.total, later.cards.length), (1, 0));
    expect(later.nextDue!.isAfter(now), isTrue);
    final wrong = reschedule(null, false, now);
    expect(wrong.card.due.difference(now), lessThan(const Duration(hours: 1)));
  });

  test('o melhor lance está certo sem chamar o motor; um lance que perde, não', () async {
    final move = played(1, true).moves.single;
    Future<Evaluation> losing(_) async => const Evaluation(10, null, ['d5d2']);
    expect((await judge(move, 'd2d5', (_) => throw StateError(''))).isBest, isTrue);
    final wrong = await judge(move, 'e1f1', losing);
    expect(wrong.correct, isFalse);
    expect(wrong.why, contains('chance de vitória'));
    expect((await judge(move, null, losing)).attempt, isNull);
    expect(() => judge(move, 'e1e5', losing), throwsArgumentError);
  });

  test('lance bom que não é o primeiro: explica o seu e compara em uma linha', () async {
    final move = played(1, true).moves.single;
    Future<Evaluation> same(_) async => Evaluation(move.winBefore, null, const []);
    final other = await judge(move, 'd2d4', same);
    expect((other.correct, other.isBest, other.equal), (true, false, true));
    expect(other.why, contains('chance de vitória'));
    expect(other.comparison, contains('igualmente bons'));
    Future<Evaluation> slightly(_) async => Evaluation(move.winBefore - 4, null, const []);
    final worse = await judge(move, 'd2d4', slightly);
    expect(worse.equal, isFalse);
    expect(worse.comparison, contains('Um pouco melhor'));
  });

  test('conferir um lance funciona com a análise parada, e a agenda fica gravada', () async {
    final folder = Directory.systemTemp.createTempSync('blunderlog');
    addTearDown(() => folder.deleteSync(recursive: true));
    Library open() => Library(folder, startEngine: () => ProcessChannel.start(stockfish!));
    final library = open();
    await library.load();
    library.username = 'aluno';
    Directory('${folder.path}/partidas/aluno').createSync(recursive: true);
    final move = played(1, true).moves.single;
    final answer = await judge(move, 'd2d3', library.evaluate);
    expect(answer.correct, isFalse);
    await library.review(move.position, answer.correct);
    expect(File('${folder.path}/partidas/aluno/agenda.fsrs').existsSync(), isTrue);
  }, skip: stockfish == null ? 'precisa de STOCKFISH' : false);
}
