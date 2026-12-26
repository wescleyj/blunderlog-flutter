/// Maia-1 1100 (https://github.com/CSSLab/maia-chess, GPL-3.0): rede que prevê o lance que uma
/// pessoa faria. Aqui ela só escolhe, entre lances que o Stockfish já aprovou, qual ensinar.
///
/// A rede é pequena (6 blocos de 64 filtros) e roda em Dart, sem outro motor. As contas
/// seguem o Leela Chess Zero (encoder.cc, network_legacy.cc e network_blas.cc) e os testes
/// conferem os números contra o lc0.
library;

import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:dartchess/dartchess.dart';

import 'analyzer.dart' show Human;
import 'board.dart';

const _channels = 64, _policyPlanes = 73, _inputPlanes = 112;

/// A ordem das camadas no Leela (a do dartchess põe o rei antes da dama).
const _roles = [Role.pawn, Role.knight, Role.bishop, Role.rook, Role.queen, Role.king];

typedef _Conv = ({Float32List weights, Float32List biases});

typedef _Block = ({
  _Conv first,
  _Conv second,
  Float32List w1,
  Float32List b1,
  Float32List w2,
  Float32List b2,
});

/// A conta roda fora da thread da tela. Fica aqui em cima para o isolate levar só a rede.
Human maiaHuman(Maia maia) =>
    (history) => Isolate.run(() => maia.policy(history));

/// Só carrega a rede quando a análise precisa dela pela primeira vez, e fora da thread da tela:
/// abrir o app não paga por isso.
Human lazyMaia(Future<Uint8List> Function() load) {
  Future<Human>? ready;
  return (history) async => (await (ready ??= load().then(_parse).then(maiaHuman)))(history);
}

Future<Maia> _parse(Uint8List bytes) => Isolate.run(() => Maia.parse(bytes));

class Maia {
  Maia._(this._input, this._blocks, this._policy1, this._policy);

  /// [bytes] é o arquivo `.pb.gz` publicado pelo projeto Maia.
  factory Maia.parse(List<int> bytes) {
    final net = _fields(Uint8List.fromList(gzip.decode(bytes)));
    final weights = _fields(net[10]!.single);
    final blocks = <_Block>[];
    for (final data in weights[2]!) {
      final block = _fields(data);
      final se = _fields(block[3]!.single);
      blocks.add((
        first: _conv(block[1]!.single),
        second: _conv(block[2]!.single),
        w1: _layer(se[1]!.single),
        b1: _layer(se[2]!.single),
        w2: _layer(se[3]!.single),
        b2: _layer(se[4]!.single),
      ));
    }
    return Maia._(
      _conv(weights[1]!.single),
      blocks,
      _conv(weights[11]!.single),
      _conv(weights[3]!.single),
    );
  }

  final _Conv _input, _policy1, _policy;
  final List<_Block> _blocks;

  /// A chance de cada lance legal (UCI comum). [history] vai do começo até a posição atual.
  Map<String, double> policy(List<Position> history) {
    var x = _relu(_convolve(_encode(history), _input, _channels));
    for (final block in _blocks) {
      final y = _relu(_convolve(x, block.first, _channels));
      x = _squeeze(_convolve(y, block.second, _channels), x, block);
    }
    final head = _relu(_convolve(x, _policy1, _channels));
    final out = _convolve(head, _policy, _policyPlanes);

    final pos = history.last;
    final logits = <String, double>{};
    for (final move in legalMoves(pos)) {
      logits[uciOf(pos, move)] = out[_index(pos, move)];
    }
    if (logits.isEmpty) return logits;
    final top = logits.values.reduce(max);
    final total = logits.values.fold(0.0, (sum, v) => sum + exp(v - top));
    return {for (final e in logits.entries) e.key: exp(e.value - top) / total};
  }
}

/// Onde a saída da rede guarda este lance: plano (direção e distância) e casa de partida,
/// sempre vistos por quem vai jogar.
int _index(Position pos, NormalMove move) {
  final flip = pos.turn == Side.black ? 56 : 0;
  final from = move.from ^ flip, to = landing(pos, move) ^ flip;
  // Para o Leela, rocar é o rei capturar a torre.
  final target = isCastling(pos, move) ? (from & 56) + ((to & 7) > (from & 7) ? 7 : 0) : to;
  final dr = (target >> 3) - (from >> 3), df = (target & 7) - (from & 7);
  final promotion = move.promotion;
  final int plane;
  if (promotion != null && promotion != Role.knight) {
    const order = [Role.rook, Role.bishop, Role.queen];
    plane = 64 + (df + 1) * 3 + order.indexOf(promotion);
  } else if (dr != 0 && df != 0 && dr.abs() != df.abs()) {
    const jumps = [(2, 1), (1, 2), (-1, 2), (-2, 1), (-2, -1), (-1, -2), (1, -2), (2, -1)];
    plane = 56 + jumps.indexOf((dr, df));
  } else {
    const directions = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)];
    plane = directions.indexOf((dr.sign, df.sign)) * 7 + max<int>(dr.abs(), df.abs()) - 1;
  }
  return plane * 64 + from;
}

String _key(Position pos) => pos.fen.split(' ').take(4).join(' ');

/// As 112 camadas 8x8 da entrada: 8 posições de 13 camadas e mais 8 sobre o estado do jogo.
Float32List _encode(List<Position> history) {
  final planes = Float32List(_inputPlanes * 64);
  final now = history.last;
  final us = now.turn;
  final flip = us == Side.black ? 56 : 0;
  void fill(int plane, double value) => planes.fillRange(plane * 64, plane * 64 + 64, value);

  var index = history.length - 1;
  for (var i = 0; i < 8; i++, index--) {
    final pos = history[max(index, 0)];
    // Antes do começo o Leela repete a primeira posição, menos a inicial.
    if (index < 0 && _key(pos) == _key(Chess.initial)) break;
    for (final (offset, side) in [(0, us), (6, us.opposite)]) {
      for (final (kind, role) in _roles.indexed) {
        for (final square in pos.board.piecesOf(side, role).squares) {
          planes[(i * 13 + offset + kind) * 64 + (square ^ flip)] = 1;
        }
      }
    }
    final at = max(index, 0);
    if (history.take(at).any((earlier) => _key(earlier) == _key(pos))) fill(i * 13 + 12, 1);
  }

  bool rook(Side side, CastlingSide wing) => now.castles.rookOf(side, wing) != null;
  if (rook(us, CastlingSide.queen)) fill(104, 1);
  if (rook(us, CastlingSide.king)) fill(105, 1);
  if (rook(us.opposite, CastlingSide.queen)) fill(106, 1);
  if (rook(us.opposite, CastlingSide.king)) fill(107, 1);
  if (us == Side.black) fill(108, 1);
  fill(109, now.halfmoves.toDouble());
  fill(111, 1);
  return planes;
}

/// Convolução 3x3 (com borda zero) mais o viés.
Float32List _convolve(Float32List input, _Conv conv, int outputs) {
  final inputs = input.length ~/ 64;
  final weights = conv.weights;
  final out = Float32List(outputs * 64);
  var w = 0;
  for (var o = 0; o < outputs; o++) {
    final base = o * 64;
    out.fillRange(base, base + 64, conv.biases[o]);
    for (var i = 0; i < inputs; i++) {
      final from = i * 64;
      for (var dr = -1; dr <= 1; dr++) {
        for (var df = -1; df <= 1; df++) {
          final k = weights[w++];
          final shift = from + dr * 8 + df - base;
          final left = df < 0 ? 1 : 0, right = df > 0 ? 7 : 8;
          for (var r = dr < 0 ? 1 : 0; r < (dr > 0 ? 7 : 8); r++) {
            for (var s = base + r * 8 + left; s < base + r * 8 + right; s++) {
              out[s] += k * input[s + shift];
            }
          }
        }
      }
    }
  }
  return out;
}

Float32List _relu(Float32List x) {
  for (var i = 0; i < x.length; i++) {
    if (x[i] < 0) x[i] = 0;
  }
  return x;
}

/// Squeeze-and-excitation: pesa cada canal pela média dele, soma o atalho e aplica ReLU.
Float32List _squeeze(Float32List z, Float32List residual, _Block block) {
  final pool = Float32List(_channels);
  for (var c = 0; c < _channels; c++) {
    var sum = 0.0;
    for (var s = c * 64; s < c * 64 + 64; s++) {
      sum += z[s];
    }
    pool[c] = sum / 64; // o viés já veio somado por _convolve
  }
  final hidden = _relu(_dense(pool, block.w1, block.b1));
  final scale = _dense(hidden, block.w2, block.b2);
  final out = Float32List(z.length);
  for (var c = 0; c < _channels; c++) {
    final gamma = 1 / (1 + exp(-scale[c])), beta = scale[_channels + c];
    for (var s = c * 64; s < c * 64 + 64; s++) {
      final value = gamma * z[s] + residual[s] + beta;
      out[s] = value > 0 ? value : 0;
    }
  }
  return out;
}

Float32List _dense(Float32List input, Float32List weights, Float32List biases) {
  final out = Float32List.fromList(biases);
  for (var o = 0; o < out.length; o++) {
    for (var i = 0; i < input.length; i++) {
      out[o] += weights[o * input.length + i] * input[i];
    }
  }
  return out;
}

/// O suficiente de protobuf: os campos com tamanho (mensagens e bytes) e os de 4 bytes.
Map<int, List<Uint8List>> _fields(Uint8List data) {
  final fields = <int, List<Uint8List>>{};
  var at = 0;
  int varint() {
    var value = 0;
    for (var shift = 0; ; shift += 7) {
      final byte = data[at++];
      value |= (byte & 0x7f) << shift;
      if (byte < 0x80) return value;
    }
  }

  while (at < data.length) {
    final tag = varint();
    final int length;
    switch (tag & 7) {
      case 0:
        varint();
        continue;
      case 2:
        length = varint();
      case 5:
        length = 4;
      default:
        throw const FormatException('Rede em formato desconhecido');
    }
    (fields[tag >> 3] ??= []).add(Uint8List.sublistView(data, at, at + length));
    at += length;
  }
  return fields;
}

/// Uma camada guardada em 16 bits entre um mínimo e um máximo.
Float32List _layer(Uint8List data) {
  final fields = _fields(data);
  double limit(int number) =>
      ByteData.sublistView(fields[number]!.single).getFloat32(0, Endian.little);
  final low = limit(1), high = limit(2);
  final params = ByteData.sublistView(fields[3]!.single);
  return Float32List.fromList([
    for (var i = 0; i < params.lengthInBytes; i += 2)
      low + (high - low) * params.getUint16(i, Endian.little) / 65535,
  ]);
}

/// Convolução com a normalização de lote já embutida nos pesos.
_Conv _conv(Uint8List data) {
  final fields = _fields(data);
  Float32List? read(int number) => fields[number] == null ? null : _layer(fields[number]!.single);
  final weights = read(1)!;
  final means = read(3), deviations = read(4);
  if (means == null || deviations == null) return (weights: weights, biases: read(2)!);
  final biases = read(2) ?? Float32List(means.length);
  final gammas = read(5), betas = read(6);
  final inputs = weights.length ~/ biases.length;
  final folded = Float32List(biases.length);
  for (var o = 0; o < biases.length; o++) {
    final gamma = (gammas?[o] ?? 1) / sqrt(deviations[o] + 1e-5);
    for (var c = 0; c < inputs; c++) {
      weights[o * inputs + c] *= gamma;
    }
    folded[o] = -gamma * (means[o] - biases[o]) + (betas?[o] ?? 0);
  }
  return (weights: weights, biases: folded);
}
