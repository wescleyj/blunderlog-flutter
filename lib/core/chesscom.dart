/// Importa partidas da API pública do Chess.com (somente leitura, sem chave).
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'l10n.dart';
import 'models.dart';
import 'openings.dart';
import 'pgn.dart';

const _api = 'https://api.chess.com/pub/player';
const _userAgent = 'blunderlog/0.1 (+https://github.com/wescleyj/blunderlog-flutter)';
const _draws = {
  'agreed',
  'repetition',
  'stalemate',
  'insufficient',
  '50move',
  'timevsinsufficient',
};
final usernamePattern = RegExp(r'^[A-Za-z0-9_-]{3,25}$');

/// Falha ao buscar partidas num dos sites; a mensagem está pronta para mostrar na tela.
class SiteError implements Exception {
  SiteError(this.message);
  final String message;
  @override
  String toString() => message;
}

class ChessComError extends SiteError {
  ChessComError(super.message);
}

class ChessCom {
  ChessCom([http.Client? client, this.wait = const Duration(seconds: 10)])
    : _http = client ?? http.Client();

  final http.Client _http;
  final Duration wait;

  Future<Map<String, dynamic>> _get(String url) async {
    // A API pede requisições em série; quando responde 429, espera e tenta de novo.
    for (var attempt = 0; attempt < 4; attempt++) {
      final http.Response response;
      try {
        response = await _http
            .get(Uri.parse(url), headers: {'User-Agent': _userAgent})
            .timeout(const Duration(seconds: 30));
      } catch (_) {
        throw ChessComError(
          tr(
            'Não consegui falar com o Chess.com. Tente de novo.',
            "Couldn't reach Chess.com. Try again.",
          ),
        );
      }
      if (response.statusCode == 404)
        throw ChessComError(
          tr('O Chess.com não encontrou esse usuário.', "Chess.com couldn't find that user."),
        );
      if (response.statusCode == 429) {
        await Future<void>.delayed(wait * (attempt + 1));
        continue;
      }
      if (response.statusCode >= 400) {
        throw ChessComError(
          tr(
            'O Chess.com respondeu com erro ${response.statusCode}.',
            'Chess.com returned error ${response.statusCode}.',
          ),
        );
      }
      try {
        return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      } catch (_) {
        throw ChessComError(
          tr(
            'O Chess.com respondeu algo que não entendi.',
            "Chess.com sent a reply I couldn't read.",
          ),
        );
      }
    }
    throw ChessComError(
      tr(
        'O Chess.com limitou as requisições. Tente de novo em alguns minutos.',
        "Chess.com is rate limiting. Try again in a few minutes.",
      ),
    );
  }

  /// Da mais recente para a mais antiga, até [limit] partidas. Para no primeiro mês anterior
  /// a [since]: é o que torna rápido buscar a partida que acabou de terminar.
  Future<List<Game>> games(String username, {int limit = 200, DateTime? since}) async {
    final user = username.toLowerCase();
    final archives = (await _get('$_api/$user/games/archives'))['archives'] as List;
    final found = <Game>[];
    for (final url in archives.reversed) {
      // Só seguimos endereços da própria API, nunca o que vier no corpo da resposta.
      final match = RegExp(r'/games/(\d{4})/(\d{2})$').firstMatch('$url');
      if (match == null) continue;
      final year = int.parse(match[1]!), month = int.parse(match[2]!);
      if (since != null && (year < since.year || (year == since.year && month < since.month))) {
        break;
      }
      final list = (await _get('$_api/$user/games/${match[1]}/${match[2]}'))['games'] as List;
      for (final raw in list.reversed) {
        final game = normalize(raw, username);
        if (game != null) found.add(game);
        if (found.length >= limit) return found;
      }
    }
    return found;
  }
}

/// Uma partida em formato inesperado é pulada: ela não pode derrubar as outras.
Game? normalize(Object? raw, String username) {
  try {
    final map = raw as Map<String, dynamic>;
    if (map['rules'] != 'chess') return null;
    final pgn = map['pgn'] as String;
    final id = '${map['uuid'] ?? map['url']}';
    if (pgn.isEmpty || pgn.length > maxPgnChars || id.length > 128) return null;
    final white = map['white'] as Map, black = map['black'] as Map;
    final isWhite = '${white['username']}'.toLowerCase() == username.toLowerCase();
    final me = isWhite ? white : black, other = isWhite ? black : white;
    final (base, increment) = parseTimeControl('${map['time_control'] ?? ''}');
    final url = '${map['url']}';
    final eco = '${map['eco'] ?? _header(pgn, 'ECOUrl')}';
    return Game(
      id: id,
      // O endereço vira um link: só aceitamos páginas do próprio Chess.com.
      url: url.startsWith('https://www.chess.com/') && url.length <= 300 ? url : '',
      pgn: pgn,
      color: isWhite ? 'white' : 'black',
      result: me['result'] == 'win' ? 'win' : (_draws.contains(me['result']) ? 'draw' : 'loss'),
      opponent: cut('${other['username']}', 64),
      timeClass: cut('${map['time_class'] ?? ''}', 16),
      baseSeconds: base,
      increment: increment,
      opening: openingFor(cut(familyFromUrl(Uri.decodeComponent(eco)), 120), pgn),
      playedAt: DateTime.fromMillisecondsSinceEpoch((map['end_time'] as int) * 1000, isUtc: true),
    );
  } catch (_) {
    return null;
  }
}

String cut(String value, int limit) => value.length > limit ? value.substring(0, limit) : value;

/// '180+2' vira (180, 2). Correspondência ('1/86400') não tem relógio útil.
(int?, int) parseTimeControl(String value) {
  final match = RegExp(r'^(\d{1,6})(?:\+(\d{1,4}))?$').firstMatch(value);
  if (match == null) return (null, 0);
  return (int.parse(match[1]!), int.parse(match[2] ?? '0'));
}

String _header(String pgn, String name) =>
    RegExp('^\\[$name "([^"]*)"\\]', multiLine: true).firstMatch(pgn)?[1] ?? '';
