import 'package:blunderlog/core/board.dart';
import 'package:blunderlog/core/chesscom.dart';
import 'package:blunderlog/core/classify.dart';
import 'package:blunderlog/core/diagnose.dart';
import 'package:blunderlog/core/models.dart';
import 'package:blunderlog/core/engine.dart';
import 'package:blunderlog/core/insights.dart';
import 'package:blunderlog/core/openings.dart';
import 'package:blunderlog/core/pgn.dart';
import 'package:dartchess/dartchess.dart' hide Move;
import 'package:flutter_test/flutter_test.dart' hide Evaluation;

import 'support/data.dart';

Kind found(
  String fen,
  String played, {
  List<String> best = const [],
  List<String> reply = const [],
  int? mateBefore,
  int? mateAfter,
  String phase = 'middlegame',
}) {
  final pos = fromFen(fen);
  return kind(
    pos,
    parseUci(pos, played)!,
    best: best,
    reply: reply,
    mateBefore: mateBefore,
    mateAfter: mateAfter,
    gamePhase: phase,
  );
}

void main() {
  group('tipo de erro', () {
    test('dama entregue a um peão é peça pendurada', () {
      final result = found('4k3/8/4p3/8/8/8/8/3QK3 w - - 0 1', 'd1d5', reply: ['e6d5']);
      expect(result.name, 'hung_piece');
      expect(result.detail, {'piece': 'queen', 'square': 'd5', 'moved_there': true});
    });

    test('troca igual não é peça pendurada', () {
      final result = found('4k3/8/4p3/3n4/8/2N5/8/4K3 w - - 0 1', 'c3d5', reply: ['e6d5']);
      expect(result.name, isNot('hung_piece'));
    });

    test('ataque duplo de cavalo', () {
      final result = found(
        '4k3/8/8/8/1n6/8/7P/R3K3 w - - 0 1',
        'h2h3',
        reply: ['b4c2', 'e1d2', 'c2a1'],
      );
      expect(result.name, 'allowed_fork');
      expect({for (final t in result.detail['targets']) t['square']}, {'a1', 'e1'});
    });

    test('peça de graça ignorada', () {
      final result = found('4k3/8/8/3r4/8/8/3Q4/4K3 w - - 0 1', 'e1f1', best: ['d2d5']);
      expect(result.name, 'missed_capture');
      expect(result.detail, {'piece': 'rook', 'square': 'd5'});
    });

    test('mate perdido e mate permitido', () {
      const fen = '6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1';
      final missed = found(fen, 'h2h3', best: ['a1a8'], mateBefore: 1);
      expect((missed.name, missed.detail['mate_in']), ('missed_mate', 1));
      final allowed = found(fen, 'h2h3', mateAfter: -2);
      expect((allowed.name, allowed.detail['mate_in']), ('allowed_mate', 2));
    });

    test('peão na frente do rei rocado', () {
      expect(found('6k1/8/8/8/8/8/5PPP/3Q2K1 w - - 0 1', 'g2g4').name, 'king_safety');
    });

    test('gravidade e fase', () {
      expect([4.9, 5.0, 10.0, 15.0].map(severity), ['', 'inaccuracy', 'mistake', 'blunder']);
      expect(phase(Chess.initial), 'opening');
      expect(phase(fromFen('4k3/pppp4/8/8/8/8/PPPP4/R3K3 w - - 0 30')), 'endgame');
    });
  });

  group('regras calibradas', () {
    test('peça já atacada é ameaça ignorada; levada até lá é peça pendurada', () {
      // A torre em a1 já estava sob o bispo de e5.
      final ignored = found('4k3/8/8/4b3/8/8/7P/R3K3 w - - 0 1', 'h2h3', reply: ['e5a1']);
      expect((ignored.name, ignored.detail['square']), ('ignored_threat', 'a1'));
    });

    test('peão solto que dava para ganhar, e peão entregue', () {
      const fen = '4k3/8/8/3p4/8/2N5/8/4K3 w - - 0 1';
      expect(found(fen, 'e1e2', best: ['c3d5']).name, 'missed_pawn');
      final lost = found('4k3/8/4p3/8/8/8/3P4/4K3 w - - 0 1', 'd2d4', reply: ['e6e5', 'd4e5']);
      expect(lost.name, isNot('lost_pawn')); // a troca devolve o peão
      final given = found(
        '4k3/8/4p3/8/8/8/3P4/4K3 w - - 0 1',
        'd2d4',
        reply: ['e6e5', 'e1e2', 'e5d4'],
      );
      expect(given.name, 'lost_pawn');
    });

    test('sem causa visível não vira lição de abertura nem de final', () {
      final opening = found(Chess.initial.fen, 'a2a3', phase: 'opening');
      expect(opening.name, 'positional');
      final queen = found(
        'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',
        'd1h5',
        phase: 'opening',
      );
      expect(queen.name, 'opening_principles');
      const ending = '4k3/8/8/8/8/8/4P3/R3K3 w - - 0 1';
      expect(found(ending, 'a1a2', best: ['e1d2'], phase: 'endgame').name, 'endgame_technique');
      expect(found(ending, 'a1a2', best: ['a1b1'], phase: 'endgame').name, 'positional');
    });

    test('queda em posição que continua ganha não vira erro', () {
      Raw raw(double before, double after) => (
        fen: '4k3/8/8/3r4/8/8/3Q4/4K3 w - - 0 1',
        uci: 'e1f1',
        phase: 'middlegame',
        winBefore: before,
        winAfter: after,
        loss: before - after,
        mateBefore: null,
        mateAfter: null,
        shallowLoss: before - after,
        bestLine: const ['d2d5'],
        replyLine: const [],
      );
      expect(diagnose(raw(100, 86)).severity, 'inaccuracy');
      expect(diagnose(raw(99, 83)).severity, 'blunder');
      expect(diagnose(raw(60, 40)).severity, 'blunder');
    });

    test('lance salvo por uma regra antiga é reclassificado na carga', () {
      final old = played(1, true).moves.single.toJson()
        ..remove('rules')
        ..addAll({'kind': 'positional', 'winBefore': 100.0, 'winAfter': 86.0, 'loss': 14.0});
      final loaded = Move.fromJson(old);
      expect((loaded.kind, loaded.severity), ('missed_capture', 'inaccuracy'));
      expect(Move.fromJson(loaded.toJson()).toJson(), loaded.toJson());
    });

    test('um tipo some depois de dez partidas sem ele e volta como recaída', () {
      final history = [played(1, true), for (var n = 2; n <= 11; n++) played(n, false)];
      expect(Insights(history).ranking(), isEmpty);
      history.add(played(12, true));
      expect(Insights(history).ranking().single.relapse, isTrue);
    });
  });

  test('o roque é guardado como e1g1 e descrito como roque', () {
    final pos = fromFen('4k3/8/8/8/8/8/8/4K2R w K - 0 1');
    final move = parseUci(pos, 'e1g1')!;
    expect(uciOf(pos, move), 'e1g1');
    expect(describe(pos, move), 'roque pequeno (O-O)');
    expect(isCapture(pos, move), isFalse);
  });

  test('a linha do motor vem do ponto de vista das brancas', () {
    final info = parseInfo('info depth 9 multipv 1 score cp 100 nodes 5 pv e7e5 g1f3', Side.black)!;
    expect(info.$2.whiteWin, lessThan(50));
    expect(info.$2.line, ['e7e5', 'g1f3']);
    final mate = parseInfo('info depth 9 score mate 2 pv d8h4', Side.black)!;
    expect(mate.$2.whiteMate, -2);
    expect(parseInfo('info string qualquer coisa', Side.white), isNull);
  });

  group('importação', () {
    test('converte uma partida da API', () {
      final game = normalize(rawGame(), 'aluno')!;
      expect(
        (game.color, game.result, game.baseSeconds, game.increment),
        ('white', 'loss', 180, 2),
      );
      expect(game.opening, 'Abertura Italiana');
    });

    test('formato estranho é pulado, sem derrubar as outras', () {
      for (final raw in [
        null,
        'texto',
        <String, dynamic>{},
        rawGame({'rules': 'chess960'}),
        rawGame({'pgn': 'x' * 100001}),
        rawGame({'end_time': 'ontem'}),
        rawGame({'white': null}),
      ]) {
        expect(normalize(raw, 'aluno'), isNull);
      }
    });

    test('endereço de fora do Chess.com não vira link', () {
      expect(normalize(rawGame({'url': 'https://exemplo.invalid/x'}), 'aluno')!.url, '');
    });

    test('nome da abertura', () {
      expect(
        familyFromUrl('https://www.chess.com/openings/Sicilian-Defense-Open-2...d6'),
        'Defesa Siciliana',
      );
      expect(familyFromUrl(''), '');
    });

    test('relógio do PGN', () {
      final moves = readMoves(samplePgn, 180, 2);
      expect(moves.length, 14);
      expect((moves[0].clockBefore, moves[0].secondsSpent), (180, 2));
      expect(moves[2].clockBefore, 180);
    });
  });

  group('o que se repete', () {
    test('acertar três vezes seguidas supera a posição; errar depois é recaída', () {
      final history = [played(1, true), played(2, true)];
      var insights = Insights(history);
      expect(insights.repeated(), hasLength(1));
      history.addAll([played(3, false), played(4, false), played(5, false)]);
      insights = Insights(history);
      expect(insights.repeated(), isEmpty);
      expect(insights.ranking(), isEmpty);
      expect(insights.repeated(overcome: true), hasLength(1));
      history.add(played(6, true));
      insights = Insights(history);
      expect(insights.ranking().single.relapse, isTrue);
      expect(insights.repeated().single.state.relapse, isTrue);
    });

    test('a história do erro tem os passos com tabuleiro', () {
      final story = steps(played(1, true).moves.single);
      expect(story.map((s) => s.key), ['before', 'played', 'better']);
      expect(story.last.text, contains('Ganha a torre com segurança.'));
    });
  });
}
