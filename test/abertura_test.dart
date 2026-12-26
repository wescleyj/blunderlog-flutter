import 'package:blunderlog/core/models.dart';
import 'package:blunderlog/core/openings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const pawn = 'Abertura do Peão da Dama';
  String named(String pgn, [String stored = pawn]) => openingFor(stored, pgn);

  test('d4 com Bf4 cedo é Sistema Londres, seja qual for o nome do site', () {
    for (final pgn in [
      '1. d4 d5 2. Bf4 Nf6 *', // acelerado
      '1. d4 {[%clk 0:02:59]} 1... Nc6 {[%clk 0:02:58]} 2. Bf4 {[%clk 0:02:57]} e6 *',
      '1. d4 Nf6 2. Nf3 e6 3. Bf4 *', // clássico
      '1. d4 d5 2. e3 Nf6 3. Nf3 c5 4. Bf4 *', // lance do bispo atrasado
    ]) {
      expect(named(pgn), 'Sistema Londres', reason: pgn);
    }
    expect(named('1. d4 Nf6 2. Bf4 d6 *', 'Indian Game'), 'Sistema Londres');
  });

  test('quando o oponente tira o jogo do Londres, o nome do site fica', () {
    expect(
      named('1. d4 e5 2. dxe5 d5 3. Bf4 *', 'Englund Gambit'),
      'Englund Gambit',
    );
    expect(
      named('1. d4 c5 2. dxc5 Nc6 3. Bf4 *', 'Old Benoni Defense'),
      'Old Benoni Defense',
    );
    expect(
      named('1. e4 d5 2. exd5 Qxd5 3. d4 Qd8 4. Bf4 *', 'Defesa Escandinava'),
      'Defesa Escandinava',
    );
  });

  test('c4 antes do bispo é Gambito da Dama, e sem Bf4 cedo não é Londres', () {
    expect(
      named('1. d4 d5 2. c4 e6 3. Nc3 Nf6 4. Bf4 *', 'Gambito da Dama'),
      'Gambito da Dama',
    );
    expect(named('1. d4 d5 2. Nf3 Nf6 3. e3 e6 4. Bd3 c5 5. Bf4 *'), pawn);
    expect(
      named('1. e4 c6 2. d4 d5 *', 'Defesa Caro-Kann'),
      'Defesa Caro-Kann',
    );
    expect(named('texto qualquer', ''), '');
    expect(named('', pawn), pawn);
  });

  test('partida já guardada ganha o nome certo ao abrir o app', () {
    final game = Game.fromJson({
      'id': 'x',
      'url': '',
      'pgn': '1. d4 d5 2. Bf4 *',
      'color': 'white',
      'result': 'win',
      'opponent': 'rival',
      'timeClass': 'blitz',
      'baseSeconds': 180,
      'increment': 0,
      'opening': pawn,
      'playedAt': '2026-12-01T00:00:00.000Z',
      'status': 'done',
      'moves': <Object>[],
    });
    expect(game.opening, 'Sistema Londres');
  });
}
