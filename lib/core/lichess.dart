/// Importa partidas da API pública do Lichess (somente leitura, sem chave).
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'chesscom.dart';
import 'l10n.dart';
import 'models.dart';
import 'openings.dart';
import 'pgn.dart';

const _api = 'https://lichess.org/api/games/user';
const _userAgent = 'blunderlog/0.1 (+https://github.com/wescleyj/blunderlog-flutter)';
const _maxBytes = 20 * 1000 * 1000;
final lichessPattern = RegExp(r'^[A-Za-z0-9_-]{2,30}$');

/// Partidas que não chegaram a ser jogadas até o fim.
const _unfinished = {'created', 'started', 'aborted', 'noStart'};

/// Como o fim aparece no cabeçalho Termination do Chess.com, que é o que os Padrões leem.
const _endings = {
  'mate': 'checkmate',
  'resign': 'resignation',
  'outoftime': 'on time',
  'timeout': 'abandoned',
};

class Lichess {
  Lichess([http.Client? client]) : _http = client ?? http.Client();

  final http.Client _http;

  /// Da mais recente para a mais antiga, até [limit] partidas, criadas depois de [since].
  Future<List<Game>> games(String username, {int limit = 200, DateTime? since}) async {
    final url = Uri.parse('$_api/${username.toLowerCase()}').replace(
      queryParameters: {
        'max': '$limit',
        'pgnInJson': 'true',
        'clocks': 'true',
        'opening': 'true',
        if (since != null) 'since': '${since.millisecondsSinceEpoch}',
      },
    );
    final http.Response response;
    try {
      // Sem chave, o Lichess entrega cerca de 25 partidas por segundo.
      response = await _http
          .get(url, headers: {'User-Agent': _userAgent, 'Accept': 'application/x-ndjson'})
          .timeout(const Duration(seconds: 60));
    } catch (_) {
      throw SiteError(
        tr(
          'Não consegui falar com o Lichess. Tente de novo.',
          "Couldn't reach Lichess. Try again.",
        ),
      );
    }
    if (response.statusCode == 404)
      throw SiteError(
        tr('O Lichess não encontrou esse usuário.', "Lichess couldn't find that user."),
      );
    // O Lichess pede um minuto de espera: melhor avisar que prender a importação.
    if (response.statusCode == 429) {
      throw SiteError(
        tr(
          'O Lichess limitou as requisições. Tente de novo em um minuto.',
          "Lichess is rate limiting. Try again in a minute.",
        ),
      );
    }
    if (response.statusCode >= 400) {
      throw SiteError(
        tr(
          'O Lichess respondeu com erro ${response.statusCode}.',
          'Lichess returned error ${response.statusCode}.',
        ),
      );
    }
    if (response.bodyBytes.length > _maxBytes) {
      throw SiteError(
        tr(
          'O Lichess respondeu mais do que o app aceita.',
          "Lichess sent more than the app accepts.",
        ),
      );
    }
    // Uma partida por linha.
    final found = <Game>[];
    var readable = false, lines = 0;
    for (final line in const LineSplitter().convert(
      utf8.decode(response.bodyBytes, allowMalformed: true),
    )) {
      if (line.trim().isEmpty) continue;
      lines++;
      final Object? raw;
      try {
        raw = jsonDecode(line);
      } catch (_) {
        continue;
      }
      readable = true;
      final game = normalizeLichess(raw, username);
      if (game != null) found.add(game);
      if (found.length >= limit) break;
    }
    if (lines > 0 && !readable)
      throw SiteError(
        tr('O Lichess respondeu algo que não entendi.', "Lichess sent a reply I couldn't read."),
      );
    return found;
  }
}

/// Uma partida em formato inesperado é pulada: ela não pode derrubar as outras.
Game? normalizeLichess(Object? raw, String username) {
  try {
    final map = raw as Map<String, dynamic>;
    // "import" é PGN que alguém colou no site, não partida jogada lá.
    if (map['variant'] != 'standard' || map['source'] == 'import') return null;
    final status = '${map['status']}';
    if (_unfinished.contains(status)) return null;
    final id = map['id'] as String;
    if (!RegExp(r'^[A-Za-z0-9]{8,12}$').hasMatch(id)) return null;
    var pgn = map['pgn'] as String;
    if (pgn.isEmpty || pgn.length > maxPgnChars) return null;
    final players = map['players'] as Map;
    final white = players['white'] as Map, black = players['black'] as Map;
    // Contra o computador do site não entra, como no Chess.com.
    if (white['aiLevel'] != null || black['aiLevel'] != null) return null;
    String name(Map side) => '${(side['user'] as Map?)?['name'] ?? tr('Anônimo', 'Anonymous')}';
    final mine = username.toLowerCase();
    final isWhite = name(white).toLowerCase() == mine;
    if (!isWhite && name(black).toLowerCase() != mine) return null;
    final color = isWhite ? 'white' : 'black';
    final winner = map['winner'];
    final ending = _endings[status];
    if (ending != null) {
      pgn = pgn.replaceFirst(RegExp(r'\[Termination "[^"]*"\]'), '[Termination "$ending"]');
    }
    final clock = map['clock'] as Map?;
    return Game(
      id: '$lichessPrefix$id',
      // O link é montado aqui; nada do que veio na resposta vira endereço.
      url: 'https://lichess.org/$id${isWhite ? '' : '/black'}',
      pgn: pgn,
      color: color,
      result: winner == null ? 'draw' : (winner == color ? 'win' : 'loss'),
      opponent: cut(name(isWhite ? black : white), 64),
      timeClass: cut('${map['speed'] ?? ''}', 16),
      baseSeconds: clock?['initial'] as int?,
      increment: clock?['increment'] as int? ?? 0,
      opening: openingFor(
        cut(familyFromName('${(map['opening'] as Map?)?['name'] ?? ''}'), 120),
        pgn,
      ),
      playedAt: DateTime.fromMillisecondsSinceEpoch(map['lastMoveAt'] as int, isUtc: true),
    );
  } catch (_) {
    return null;
  }
}
