import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:blunderlog/core/engine.dart';

/// Stockfish como processo, para testar no computador (STOCKFISH=/caminho/do/binário).
class ProcessChannel implements UciChannel {
  ProcessChannel._(this._process) {
    _process.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen(_lines.add);
  }

  static Future<Engine> start(String path) async {
    final engine = Engine(ProcessChannel._(await Process.start(path, const [])));
    await engine.start();
    return engine;
  }

  final Process _process;
  final _lines = StreamController<String>.broadcast();

  @override
  void send(String line) => _process.stdin.writeln(line);
  @override
  Stream<String> get lines => _lines.stream;
  @override
  Future<void> close() async {
    send('quit');
    await _process.exitCode.timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        _process.kill();
        return -1;
      },
    );
  }
}
