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
import 'l10n.dart';
import 'lichess.dart';
import 'maia_levels.dart';
import 'models.dart';
import 'streak.dart';
import 'training.dart';

const latestGames = 3; // ganham a análise mais funda
const importLimit = 200;

/// Só as mais recentes são analisadas, somando os dois sites; quantas, a pessoa escolhe.
const firstWindow = 30;
// Teto pelo tempo de motor: 100 partidas levaram uns 14 minutos num computador de 4 núcleos.
const windowChoices = [firstWindow, 50, 60, 70, maxWindow];
const maxWindow = 100;

class Library extends ChangeNotifier {
  Library(
    this.directory, {
    required this.startEngine,
    ChessCom? chessCom,
    Lichess? lichessApi,
    this.keepAwake,
    this.human,
    this.nets,
  }) : _chessCom = chessCom ?? ChessCom(),
       _lichess = lichessApi ?? Lichess();

  final Directory directory;
  final Future<Engine> Function() startEngine;
  final ChessCom _chessCom;
  final Lichess _lichess;

  /// Escolhe o lance a ensinar entre os bons; sem ele, vale a busca rasa do Stockfish.
  final Human? human;

  /// As redes Maia por nível; sem elas (nos testes) vale [human].
  final MaiaNets? nets;

  // Nível escolhido e último oferecido, de cada conta: quem olha a conta de outra pessoa não
  // muda o seu, e o rating que vai e volta não faz a pergunta voltar.
  final Map<String, int> _levels = {}, _offered = {};
  int get maiaLevel => _levels[profile] ?? bundledLevel;
  int? get ratingLevel => playerLevel(counted);

  /// O nível a oferecer agora, se a pessoa chegou a um novo.
  int? get levelToOffer {
    if (nets == null || !linked || importing) return null;
    final level = ratingLevel;
    if (level == null || level <= maiaLevel || level <= (_offered[profile] ?? 0)) return null;
    return level;
  }

  Future<void> offered(int level) async {
    _offered[profile] = level;
    await _saveAccount();
  }

  /// Baixa a rede, se faltar, e passa a usá-la nesta conta. Devolve se deu certo.
  Future<bool> chooseLevel(int level) async {
    final account = profile;
    try {
      await nets?.download(level);
    } catch (error) {
      debugPrint('maia $level: $error');
      return false;
    }
    _levels[account] = level;
    notifyListeners();
    await _saveAccount();
    return true;
  }

  /// Liga e desliga "não deixar a tela apagar" enquanto há análise.
  final Future<void> Function(bool)? keepAwake;

  /// A sequência é da pessoa, não de uma conta.
  late final streak = Streak(File('${directory.path}/sequencia.json'));

  final Map<String, Game> _games = {};

  /// Os nomes nos dois sites; pelo menos um fica preenchido depois da primeira importação.
  String username = ''; // Chess.com
  String lichess = '';
  bool get linked => username.isNotEmpty || lichess.isNotEmpty;

  /// Muda quando qualquer uma das contas muda.
  String get profile => '$username|$lichess';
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
  Insights get insights =>
      _insights ??= Insights(_games.values.where((g) => !g.ignored), recentGames: window);

  // Ordenar a cada linha desenhada travava a lista com centenas de partidas: guarda o resultado
  // até algo mudar.
  List<Game>? _sorted, _scoped;
  Set<String>? _scopedIds;
  void _forget() => _sorted = _scoped = _scopedIds = null;

  List<Game> get games => _sorted ??= List.unmodifiable(
    _games.values.toList()..sort((a, b) => b.playedAt.compareTo(a.playedAt)),
  );
  Game? game(String id) => _games[id];
  int get analysed => _games.values.where((g) => g.status == GameStatus.done).length;

  final Set<String> _wanted = {};

  /// Quantas partidas recentes entram na análise.
  int window = firstWindow;

  /// As que valem para as lições, da mais recente para a mais antiga.
  List<Game> get counted => games.where((g) => !g.ignored).toList();

  /// As partidas em que a análise mexe: as da janela e as que a pessoa pediu.
  List<Game> get _scope {
    if (_scoped != null) return _scoped!;
    final recent = {for (final g in counted.take(window)) g.id};
    return _scoped = games.where((g) => recent.contains(g.id) || _wanted.contains(g.id)).toList();
  }

  /// Vai ser analisada (ou está sendo); as outras esperam alguém pedir.
  bool queued(String id) => (_scopedIds ??= {for (final g in _scope) g.id}).contains(id);
  int get waiting => _scope.where((g) => g.status == GameStatus.pending).length;
  int get scopeSize => _scope.where((g) => g.status != GameStatus.skipped).length;
  int get older => counted.skip(window).where((g) => g.status == GameStatus.pending).length;

  Future<void> analyseOlder() => setWindow(window + firstWindow);

  Future<void> setWindow(int games) async {
    window = games.clamp(firstWindow, maxWindow);
    _changed();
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
    _forget();
  }

  Future<void> setEconomy(bool on) async {
    economy = on;
    notifyListeners();
    await _saveAccount();
  }

  Future<void> setEnglish(bool on) async {
    english = on;
    // Os avisos guardados estão no outro idioma.
    syncError = engineError = '';
    _changed();
    await _saveAccount();
  }

  Future<void> setContrast(bool on) async {
    contrast = on;
    notifyListeners();
    await _saveAccount();
  }

  File get _agenda => File('${_folder(_primary).path}/agenda.fsrs');
  final Map<String, Schedule> schedule = {};

  Future<void> review(String position, bool correct) async {
    schedule[position] = reschedule(schedule[position], correct, DateTime.now().toUtc());
    await _write(_agenda, {for (final e in schedule.entries) e.key: e.value.toJson()});
    await streak.add();
    notifyListeners();
  }

  File get _account => File('${directory.path}/conta.json');
  Directory get _root => Directory('${directory.path}/partidas');
  // Cada conta tem a sua pasta: trocar de usuário não mistura nem apaga análise. Os nomes só
  // chegam aqui depois de validados, e o "~" não existe em nenhum: as do Lichess não colidem
  // com as do Chess.com.
  static String _lichessKey(String name) => 'lichess~$name';

  /// Onde ficam a agenda dos cartões e o tamanho da janela.
  String get _primary => username.isNotEmpty || lichess.isEmpty ? username : _lichessKey(lichess);
  String _accountOf(Game g) => g.fromLichess ? _lichessKey(lichess) : username;
  Directory _folder(String account) => Directory('${_root.path}/$account');
  final Map<String, DateTime> _synced = {};
  // O identificador vem de fora: o nome do arquivo é o resumo dele.
  File _file(Game g) =>
      File('${_folder(_accountOf(g)).path}/${sha256.convert(utf8.encode(g.id))}.json');

  Future<void> load() async {
    await _root.create(recursive: true);
    await streak.load();
    try {
      final account = jsonDecode(await _account.readAsString()) as Map<String, dynamic>;
      final name = '${account['username'] ?? ''}';
      if (usernamePattern.hasMatch(name)) username = name;
      final other = '${account['lichess'] ?? ''}';
      if (lichessPattern.hasMatch(other)) lichess = other;
      economy = account['economy'] == true;
      contrast = account['contrast'] == true;
      // Quem já usava o app antes de haver inglês continua em português.
      english = account['language'] == 'en';
      (account['maia'] as Map?)?.forEach((k, v) {
        if (maiaLevels.contains(v)) _levels['$k'] = v as int;
      });
      (account['maiaOffered'] as Map?)?.forEach((k, v) {
        if (v is int) _offered['$k'] = v;
      });
      (account['synced'] as Map?)?.forEach((k, v) => _synced['$k'] = DateTime.parse('$v'));
      // Até a 1.3.0 a janela era de cada conta.
      final saved = account['window'] ?? (account['windows'] as Map?)?[username];
      if (saved is int) window = saved.clamp(firstWindow, maxWindow);
      // A versão 0.1.0 guardava só a data da conta atual.
      final old = account['lastSync'] as String?;
      if (old != null) _synced[username] = DateTime.parse(old);
    } catch (_) {
      // Primeira abertura.
    }
    final dates = [
      if (username.isNotEmpty) ?_synced[username],
      if (lichess.isNotEmpty) ?_synced[_lichessKey(lichess)],
    ]..sort();
    lastSync = dates.lastOrNull;
    if (linked) await _open();
    _changed();
  }

  /// Carrega as partidas das contas atuais, juntas.
  Future<void> _open() async {
    _games.clear();
    _forget();
    finished = false;
    _wanted.clear();
    schedule.clear();
    // A principal por último: a agenda dela vale sobre a da outra.
    final accounts = [
      if (lichess.isNotEmpty) _lichessKey(lichess),
      if (username.isNotEmpty) username,
    ];
    for (final account in accounts) {
      final folder = _folder(account);
      await folder.create(recursive: true);
      try {
        final saved = File('${folder.path}/agenda.fsrs');
        (jsonDecode(await saved.readAsString()) as Map<String, dynamic>).forEach(
          (position, value) => schedule[position] = Schedule.fromJson(value),
        );
      } catch (_) {
        // Ainda não treinou nada.
      }
      // A versão 0.1.0, só com Chess.com, guardava tudo direto em partidas/.
      if (account == username) {
        await for (final entry in _root.list()) {
          if (entry is File && entry.path.endsWith('.json')) {
            await entry.rename('${folder.path}/${entry.uri.pathSegments.last}');
          }
        }
      }
      await for (final entry in folder.list()) {
        if (entry is! File || !entry.path.endsWith('.json')) continue;
        try {
          final game = Game.fromJson(jsonDecode(await entry.readAsString()));
          _games[game.id] = game;
          _forget();
        } catch (_) {
          // Arquivo estragado: a próxima importação traz a partida de novo.
        }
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

  Future<void> _saveAccount() => _write(_account, {
    'username': username,
    'lichess': lichess,
    'synced': {for (final e in _synced.entries) e.key: e.value.toIso8601String()},
    'window': window,
    'economy': economy,
    'contrast': contrast,
    'language': english ? 'en' : 'pt',
    'maia': _levels,
    'maiaOffered': _offered,
  });

  /// Importa as contas ligadas. Um nome nulo mantém o que há; vazio desliga aquele site. Um nome
  /// novo que falha não toma o lugar do anterior, e a falha de um site não segura o outro.
  Future<void> sync([String? chessName, String? lichessName]) async {
    if (importing) return;
    final chess = (chessName ?? username).trim().toLowerCase();
    final other = (lichessName ?? lichess).trim().toLowerCase();
    final invalid = [
      if (chess.isNotEmpty && !usernamePattern.hasMatch(chess))
        tr('Informe um usuário válido do Chess.com.', 'Enter a valid Chess.com username.'),
      if (other.isNotEmpty && !lichessPattern.hasMatch(other))
        tr('Informe um usuário válido do Lichess.', 'Enter a valid Lichess username.'),
      if (chess.isEmpty && other.isEmpty)
        tr(
          'Informe um usuário do Chess.com ou do Lichess.',
          'Enter a Chess.com or Lichess username.',
        ),
    ];
    if (invalid.isNotEmpty) {
      syncError = invalid.join('\n');
      _changed();
      return;
    }
    importing = true;
    syncError = '';
    _changed();
    try {
      final errors = <String>[];
      final found = <Game>[];
      final fetched = <String>[];
      Future<bool> fetch(String key, Future<List<Game>> Function(DateTime? since) games) async {
        // A folga de um dia cobre fuso horário e partidas publicadas com atraso.
        final since = _synced[key]?.subtract(const Duration(days: 1));
        try {
          found.addAll(await games(since));
          fetched.add(key);
          return true;
        } on SiteError catch (error) {
          errors.add(error.message);
          return false;
        }
      }

      var nextChess = chess, nextOther = other;
      await Future.wait([
        if (chess.isNotEmpty)
          fetch(chess, (since) => _chessCom.games(chess, limit: importLimit, since: since)).then((
            ok,
          ) {
            if (!ok) nextChess = username;
          }),
        if (other.isNotEmpty)
          fetch(
            _lichessKey(other),
            (since) => _lichess.games(other, limit: importLimit, since: since),
          ).then((ok) {
            if (!ok) nextOther = lichess;
          }),
      ]);
      syncError = errors.join('\n');
      // Nunca ficar sem conta nenhuma por causa de um nome errado.
      final keep = nextChess.isEmpty && nextOther.isEmpty;
      final changed = !keep && (nextChess != username || nextOther != lichess);
      if (changed) {
        username = nextChess;
        lichess = nextOther;
        await _open();
      }
      for (final game in found) {
        if (_games.containsKey(game.id)) continue;
        _games[game.id] = game;
        _forget();
        await _write(_file(game), game.toJson());
      }
      if (fetched.isNotEmpty) {
        // Pedir de novo também tenta outra vez as que falharam.
        for (final game in _games.values) {
          if (game.status == GameStatus.failed) game.status = GameStatus.pending;
        }
        lastSync = DateTime.now().toUtc();
        for (final key in fetched) {
          _synced[key] = lastSync!;
        }
      }
      if (fetched.isNotEmpty || changed) await _saveAccount();
    } catch (error) {
      debugPrint('importação: $error');
      syncError = tr('A importação falhou.', 'The import failed.');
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
      engineError = tr(
        'O Stockfish parou. Toque em Atualizar para tentar de novo.',
        'Stockfish stopped. Tap Refresh to try again.',
      );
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
    final account = _accountOf(job);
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
        human: nets?.forLevel(maiaLevel) ?? human,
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
    if (account != _accountOf(job) || !_games.containsKey(job.id)) return; // trocou de conta
    copy.ignored = _games[job.id]!.ignored; // pode ter mudado durante a análise
    _games[job.id] = copy;
    _forget();
    await _write(_file(copy), copy.toJson());
    _changed();
  }

  void _changed() {
    _insights = null;
    _forget();
    notifyListeners();
  }
}

class _Preempted implements Exception {}
