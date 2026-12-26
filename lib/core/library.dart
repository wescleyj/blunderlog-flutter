/// O acervo no aparelho e a fila de análise: importa, grava e analisa uma partida por vez,
/// sempre a mais recente que precisa. O que no computador era o banco e o worker.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dartchess/dartchess.dart' show Position;
import 'package:flutter/foundation.dart';

import 'analyzer.dart';
import 'chesscom.dart';
import 'engine.dart';
import 'insights.dart';
import 'models.dart';
import 'streak.dart';
import 'training.dart';

const latestGames = 3; // ganham a análise mais funda
const importLimit = 200;

/// Só as mais recentes são analisadas; as anteriores, quando a pessoa pede.
const firstWindow = 30;

class Library extends ChangeNotifier {
  Library(
    this.directory, {
    required this.startEngine,
    ChessCom? chessCom,
    this.keepAwake,
    this.human,
  }) : _chessCom = chessCom ?? ChessCom();

  final Directory directory;
  final Future<Engine> Function() startEngine;
  final ChessCom _chessCom;

  /// Escolhe o lance a ensinar entre os bons; sem ele, vale a busca rasa do Stockfish.
  final Human? human;

  /// Liga e desliga "não deixar a tela apagar" enquanto há análise.
  final Future<void> Function(bool)? keepAwake;

  /// A sequência é da pessoa, não da conta do Chess.com.
  late final streak = Streak(File('${directory.path}/sequencia.json'));

  final Map<String, Game> _games = {};
  String username = '';
  DateTime? lastSync;
  String syncError = '', engineError = '';
  bool importing = false, analysing = false;

  /// Usa menos núcleos do processador: esquenta menos e demora mais.
  bool economy = false;

  /// Fundo preto e letras mais claras; vem desligado.
  bool contrast = false;

  /// Lances já analisados da partida atual, para mostrar que está andando.
  String currentGame = '';
  int currentMove = 0;

  /// A passada funda não conta em [waiting]: sem isto o motor rodaria sem aviso.
  bool deepening = false;

  /// Houve análise e ela terminou: o motor está desligado.
  bool finished = false;

  Insights? _insights;
  Insights get insights => _insights ??= Insights(_games.values.where((g) => !g.ignored));

  List<Game> get games => _games.values.toList()..sort((a, b) => b.playedAt.compareTo(a.playedAt));
  Game? game(String id) => _games[id];
  int get analysed => _games.values.where((g) => g.status == GameStatus.done).length;

  final Map<String, int> _windows = {};
  final Set<String> _wanted = {};
  int get window => _windows[username] ?? firstWindow;

  /// As que valem para as lições, da mais recente para a mais antiga.
  List<Game> get counted => games.where((g) => !g.ignored).toList();

  /// As partidas em que a análise mexe: as da janela e as que a pessoa pediu.
  List<Game> get _scope {
    final recent = {for (final g in counted.take(window)) g.id};
    return games.where((g) => recent.contains(g.id) || _wanted.contains(g.id)).toList();
  }

  /// Vai ser analisada (ou está sendo); as outras esperam alguém pedir.
  bool queued(String id) => _scope.any((g) => g.id == id);
  int get waiting => _scope.where((g) => g.status == GameStatus.pending).length;
  int get scopeSize => _scope.where((g) => g.status != GameStatus.skipped).length;
  int get older => counted.skip(window).where((g) => g.status == GameStatus.pending).length;

  Future<void> analyseOlder() async {
    _windows[username] = window + firstWindow;
    notifyListeners();
    await _saveAccount();
    await analyse();
  }

  Future<void> setIgnored(String id, bool ignored) async {
    final game = _games[id];
    if (game == null) return;
    game.ignored = ignored;
    _changed();
    await _write(_file(game), game.toJson());
    // Saindo uma das recentes, outra entra no lugar dela.
    await analyse();
  }

  Future<void> analyseGame(String id) async {
    _wanted.add(id);
    notifyListeners();
    await analyse();
  }

  @visibleForTesting
  void addForTest(Game game) {
    _games[game.id] = game;
    _insights = null;
  }

  Future<void> setEconomy(bool on) async {
    economy = on;
    notifyListeners();
    await _saveAccount();
  }

  Future<void> setContrast(bool on) async {
    contrast = on;
    notifyListeners();
    await _saveAccount();
  }

  File get _agenda => File('${_folder.path}/agenda.fsrs');
  final Map<String, Schedule> schedule = {};

  Future<void> review(String position, bool correct) async {
    schedule[position] = reschedule(schedule[position], correct, DateTime.now().toUtc());
    await _write(_agenda, {for (final e in schedule.entries) e.key: e.value.toJson()});
    await streak.add();
    notifyListeners();
  }

  File get _account => File('${directory.path}/conta.json');
  Directory get _root => Directory('${directory.path}/partidas');
  // Cada conta tem a sua pasta: trocar de usuário não mistura nem apaga análise.
  // O nome só chega aqui depois de passar por usernamePattern.
  Directory get _folder => Directory('${_root.path}/$username');
  final Map<String, DateTime> _synced = {};
  // O identificador vem de fora: o nome do arquivo é o resumo dele.
  File _file(Game g) => File('${_folder.path}/${sha256.convert(utf8.encode(g.id))}.json');

  Future<void> load() async {
    await _root.create(recursive: true);
    await streak.load();
    try {
      final account = jsonDecode(await _account.readAsString()) as Map<String, dynamic>;
      final name = account['username'] as String;
      if (usernamePattern.hasMatch(name)) username = name;
      economy = account['economy'] == true;
      contrast = account['contrast'] == true;
      (account['synced'] as Map?)?.forEach((k, v) => _synced['$k'] = DateTime.parse('$v'));
      (account['windows'] as Map?)?.forEach((k, v) {
        if (v is int) _windows['$k'] = v;
      });
      // A versão 0.1.0 guardava só a data da conta atual.
      final old = account['lastSync'] as String?;
      if (old != null) _synced[username] = DateTime.parse(old);
    } catch (_) {
      // Primeira abertura.
    }
    lastSync = _synced[username];
    if (username.isNotEmpty) await _open();
    _changed();
  }

  /// Carrega as partidas da conta atual.
  Future<void> _open() async {
    _games.clear();
    finished = false;
    _wanted.clear();
    schedule.clear();
    await _folder.create(recursive: true);
    try {
      (jsonDecode(await _agenda.readAsString()) as Map<String, dynamic>).forEach(
        (position, value) => schedule[position] = Schedule.fromJson(value),
      );
    } catch (_) {
      // Ainda não treinou nada.
    }
    // A versão 0.1.0 guardava tudo direto em partidas/.
    await for (final entry in _root.list()) {
      if (entry is File && entry.path.endsWith('.json')) {
        await entry.rename('${_folder.path}/${entry.uri.pathSegments.last}');
      }
    }
    await for (final entry in _folder.list()) {
      if (entry is! File || !entry.path.endsWith('.json')) continue;
      try {
        final game = Game.fromJson(jsonDecode(await entry.readAsString()));
        _games[game.id] = game;
      } catch (_) {
        // Arquivo estragado: a próxima importação traz a partida de novo.
      }
    }
  }

  /// Grava num arquivo ao lado e troca: fechar o app no meio não estraga o que havia.
  /// Uma gravação por vez: duas juntas disputariam o mesmo arquivo provisório.
  Future<void> _write(File file, Object json) {
    final text = jsonEncode(json);
    final done = _writing.then((_) async {
      final temporary = File('${file.path}.novo');
      await temporary.writeAsString(text, flush: true);
      await temporary.rename(file.path);
    });
    // Uma falha aparece para quem pediu, sem travar as gravações seguintes.
    _writing = done.catchError((Object _) {});
    return done;
  }

  Future<void> _writing = Future.value();

  Future<void> _saveAccount() {
    if (lastSync != null) _synced[username] = lastSync!;
    return _write(_account, {
      'username': username,
      'synced': {for (final e in _synced.entries) e.key: e.value.toIso8601String()},
      'windows': _windows,
      'economy': economy,
      'contrast': contrast,
    });
  }

  Future<void> sync([String? name]) async {
    final user = (name ?? username).trim().toLowerCase();
    if (importing) return;
    if (!usernamePattern.hasMatch(user)) {
      syncError = 'Informe um usuário válido do Chess.com.';
      _changed();
      return;
    }
    importing = true;
    syncError = '';
    _changed();
    try {
      final same = user == username;
      final last = _synced[user];
      // A folga de um dia cobre fuso horário e partidas publicadas com atraso.
      final since = last?.subtract(const Duration(days: 1));
      final found = await _chessCom.games(user, limit: importLimit, since: since);
      if (!same) {
        username = user;
        lastSync = last;
        await _open();
      }
      for (final game in found) {
        if (_games.containsKey(game.id)) continue;
        _games[game.id] = game;
        await _write(_file(game), game.toJson());
      }
      // Pedir de novo também tenta outra vez as que falharam.
      for (final game in _games.values) {
        if (game.status == GameStatus.failed) game.status = GameStatus.pending;
      }
      lastSync = DateTime.now().toUtc();
      await _saveAccount();
    } on ChessComError catch (error) {
      syncError = error.message;
    } catch (error) {
      debugPrint('importação: $error');
      syncError = 'A importação falhou.';
    }
    importing = false;
    _changed();
    await analyse();
  }

  bool _newerThan(Game game, Game job) =>
      game.status == GameStatus.pending && game.playedAt.isAfter(job.playedAt);

  /// A mais recente que precisa de algo: análise rápida, ou a funda se for das últimas.
  Game? nextJob() {
    final latest = counted.take(latestGames).toSet();
    for (final game in _scope) {
      if (game.status == GameStatus.pending) return game;
      if (game.status == GameStatus.done && !game.deep && latest.contains(game)) return game;
    }
    return null;
  }

  /// Pedidos da tela (conferir um lance), atendidos entre um lance e outro da análise.
  final List<({Position pos, Completer<Evaluation> done})> _asked = [];

  Future<Evaluation> evaluate(Position pos) {
    final done = Completer<Evaluation>();
    _asked.add((pos: pos, done: done));
    analyse();
    return done.future;
  }

  Future<void> _answerAsked(Engine engine) async {
    while (_asked.isNotEmpty) {
      final item = _asked.removeAt(0);
      try {
        item.done.complete(await engine.evaluate(item.pos, answerNodes));
      } catch (error) {
        item.done.completeError(error);
        rethrow;
      }
    }
  }

  Future<void> analyse() async {
    if (analysing || (nextJob() == null && _asked.isEmpty)) return;
    analysing = true;
    engineError = '';
    _changed();
    Engine? engine;
    var worked = false;
    try {
      await keepAwake?.call(true);
      engine = await startEngine();
      while (true) {
        await _answerAsked(engine);
        final job = nextJob();
        if (job == null) break;
        worked = true;
        finished = false;
        engine.economy(economy);
        await _analyse(job, engine);
      }
    } catch (error) {
      debugPrint('análise: $error');
      engineError = 'O Stockfish parou. Toque em Atualizar para tentar de novo.';
      for (final item in _asked) {
        item.done.completeError(EngineError(engineError));
      }
      _asked.clear();
    } finally {
      // Uma falha ao encerrar não pode deixar a fila presa como "analisando".
      try {
        await engine?.close();
        await keepAwake?.call(false);
      } catch (error) {
        debugPrint('encerrando a análise: $error');
      }
      analysing = false;
      currentGame = '';
      deepening = false;
      if (worked) finished = engineError.isEmpty;
      _changed();
      // Um pedido pode ter chegado enquanto o motor fechava.
      if (_asked.isNotEmpty) unawaited(analyse());
    }
  }

  Future<void> _analyse(Game job, Engine engine) async {
    final account = username;
    final deep = job.status == GameStatus.done;
    currentGame = job.id;
    currentMove = 0;
    deepening = deep;
    _changed();
    // Analisa numa cópia: até terminar, as telas continuam vendo o que já existia.
    final copy = Game.fromJson(job.toJson());
    try {
      await analyzeGame(
        copy,
        engine,
        effort: deep ? deepEffort : quickEffort,
        human: human,
        between: () async {
          engine.economy(economy); // vale já no próximo lance
          await _answerAsked(engine);
          currentMove++;
          notifyListeners();
          // Quem acabou de jogar não espera a análise funda de uma partida antiga.
          // Só cede a quem a fila vai pegar mesmo: ceder a uma partida desconsiderada
          // recomeçaria esta para sempre.
          if (deep && _scope.any((g) => _newerThan(g, job))) {
            throw _Preempted();
          }
        },
      );
    } on _Preempted {
      return;
    } on EngineError {
      rethrow; // O motor é o problema, não a partida.
    } catch (error, stack) {
      debugPrint('partida ${job.id}: $error\n$stack');
      copy.status = deep ? GameStatus.done : GameStatus.failed;
    }
    copy.deep = deep;
    if (account != username || !_games.containsKey(job.id)) return; // trocou de conta
    copy.ignored = _games[job.id]!.ignored; // pode ter mudado durante a análise
    _games[job.id] = copy;
    await _write(_file(copy), copy.toJson());
    _changed();
  }

  void _changed() {
    _insights = null;
    notifyListeners();
  }
}

class _Preempted implements Exception {}
