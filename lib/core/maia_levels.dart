/// A rede Maia de cada nível: qual é o nível da pessoa, de onde baixar e como conferir.
/// O app leva só a 1100; as outras são baixadas quando a pessoa pede.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'analyzer.dart' show Human;
import 'maia.dart';
import 'models.dart';

const bundledLevel = 1100;

/// Os arquivos publicados pelo projeto Maia e o resumo SHA-256 de cada um: só o que confere é
/// usado.
const _sums = {
  1100: 'e1cf1cd0c96b8a4fa6a275f4b9fd54ed1ffebf9fe44641b9fceded310e9619c4',
  1200: 'ead4ba953f233ae732999ebc1e2b675378148527ebcfad2f0acbc5e4c224d98e',
  1300: '36195f87bf4761834baa0bf87472b18509a7261a9d7d6f1a8443261369a733f2',
  1400: 'd5353ea6766356dad2d28920c6692f37a5f30963767f1a3105d33b4d0af011e8',
  1500: '35ab6f20421d59e1df3b17c5a5016947af4c6761368ef84044a9a9c7619a9a00',
  1600: 'd2c9e5948581acf4b9fc0b1e720c5dc0fe64ce80cfc4a239d3f8a42e1176c876',
  1700: 'd277eacd792d340a30abb464dc65127254e65cac57abca17facc469889b96478',
  1800: '0031ad7c4256b1fd09fbebd28418d644d68b26cd2a45df4967ccf5c7ec9c4965',
  1900: 'e2f565f42d7cd9f122557e6dc4eb84e5bbaedceda1d404dc485d3611c7c97a12',
};
final maiaLevels = List<int>.unmodifiable(_sums.keys);

Uri maiaAddress(int level) =>
    Uri.parse('https://github.com/CSSLab/maia-chess/releases/download/v1.0/maia-$level.pb.gz');

const _maxBytes = 3 * 1000 * 1000; // as redes têm cerca de 1,3 MB

// Chess.com (blitz, bullet, rápida) e Lichess blitz, que é a escala usada aqui. Fonte: tabela
// de julho de 2026 de https://chessgoals.com/rating-comparison/
const _table = [
  [500, 550, 815, 1090],
  [700, 685, 995, 1225],
  [900, 840, 1170, 1360],
  [1100, 1010, 1340, 1490],
  [1300, 1195, 1500, 1620],
  [1500, 1385, 1655, 1755],
  [1700, 1590, 1800, 1885],
  [1900, 1795, 1935, 2015],
  [2000, 1900, 1995, 2080],
];

/// O rating na escala do Lichess. Partidas por correspondência e afins não entram.
int? lichessScale(int rating, String timeClass, {required bool fromLichess}) {
  if (fromLichess) {
    return const {'bullet', 'blitz', 'rapid', 'classical'}.contains(timeClass) ? rating : null;
  }
  final column = const {'blitz': 0, 'bullet': 1, 'rapid': 2}[timeClass];
  if (column == null) return null;
  if (rating <= _table.first[column]) return _table.first[3];
  for (var i = 1; i < _table.length; i++) {
    final low = _table[i - 1], high = _table[i];
    if (rating > high[column]) continue;
    final part = (rating - low[column]) / (high[column] - low[column]);
    return (low[3] + part * (high[3] - low[3])).round();
  }
  return _table.last[3] + rating - _table.last[column];
}

final _elo = {
  'white': RegExp(r'\[WhiteElo "(\d{2,4})"\]'),
  'black': RegExp(r'\[BlackElo "(\d{2,4})"\]'),
};

const recentRated = 10, minimumRated = 5;

/// O nível em que a pessoa está hoje, pela mediana das últimas partidas ([games] da mais
/// recente para a mais antiga): 1100 a 1900, de cem em cem. Nulo com poucas partidas.
int? playerLevel(Iterable<Game> games) {
  final ratings = <int>[];
  for (final game in games) {
    final found = _elo[game.color]?.firstMatch(game.pgn);
    if (found == null) continue;
    final rating = lichessScale(
      int.parse(found[1]!),
      game.timeClass,
      fromLichess: game.fromLichess,
    );
    if (rating == null) continue;
    ratings.add(rating);
    if (ratings.length == recentRated) break;
  }
  if (ratings.length < minimumRated) return null;
  ratings.sort();
  final middle = (ratings[(ratings.length - 1) ~/ 2] + ratings[ratings.length ~/ 2]) ~/ 2;
  return (middle ~/ 100 * 100).clamp(maiaLevels.first, maiaLevels.last);
}

class MaiaNets {
  MaiaNets(this.directory, {required this.bundled, http.Client? client})
    : _http = client ?? http.Client();

  final Directory directory;

  /// Os bytes da rede 1100, que vem no app.
  final Future<Uint8List> Function() bundled;
  final http.Client _http;
  final Map<int, Human> _loaded = {};

  File _file(int level) => File('${directory.path}/maia-$level.pb.gz');
  bool has(int level) => level == bundledLevel || _file(level).existsSync();

  static bool _right(int level, List<int> bytes) =>
      sha256.convert(bytes).toString() == _sums[level];

  /// A rede do nível; sem o arquivo, ou se ele estragou, a que vem no app.
  Human forLevel(int level) => _loaded[has(level) ? level : bundledLevel] ??= lazyMaia(() async {
    if (level != bundledLevel && has(level)) {
      final bytes = await _file(level).readAsBytes();
      if (_right(level, bytes)) return bytes;
      await _file(level).delete();
    }
    return bundled();
  });

  /// Baixa a rede e só a guarda se for exatamente a publicada. Lança erro se não der.
  Future<void> download(int level) async {
    if (has(level)) return;
    final response = await _http
        .send(http.Request('GET', maiaAddress(level)))
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) throw HttpException('GitHub ${response.statusCode}');
    final bytes = <int>[];
    await for (final chunk in response.stream.timeout(const Duration(seconds: 30))) {
      bytes.addAll(chunk);
      if (bytes.length > _maxBytes) throw const HttpException('Arquivo grande demais');
    }
    if (!_right(level, bytes)) throw const HttpException('O arquivo não confere');
    await directory.create(recursive: true);
    final temporary = File('${_file(level).path}.novo');
    await temporary.writeAsBytes(bytes, flush: true);
    await temporary.rename(_file(level).path);
    _loaded.remove(level);
  }
}
