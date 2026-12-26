/// O Stockfish que vem dentro do app (biblioteca multistockfish, do Lichess).
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:multistockfish/multistockfish.dart';

import 'engine.dart';

class _PhoneChannel implements UciChannel {
  _PhoneChannel(this._stockfish);
  final Stockfish _stockfish;

  @override
  void send(String line) => _stockfish.stdin = line;
  @override
  Stream<String> get lines => _stockfish.stdout;
  @override
  Future<void> close() => _stockfish.dispose();
}

Future<Engine> startPhoneEngine() async {
  final stockfish = await Stockfish.create();
  final engine = Engine(_PhoneChannel(stockfish));
  // Metade dos núcleos: o celular precisa continuar usável e não esquentar tanto.
  try {
    await engine.start(threads: max(1, min(4, Platform.numberOfProcessors ~/ 2)));
  } catch (_) {
    // Sem isto o motor ficaria ocupando a única vaga até o app ser fechado.
    await engine.close();
    rethrow;
  }
  return engine;
}
