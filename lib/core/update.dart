/// Há versão mais nova nos releases do GitHub? O app só pergunta: quem baixa o APK é o
/// navegador, e quem instala é o Android.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'l10n.dart';

const repository = 'wescleyj/blunderlog-flutter';
const releasesPage = 'https://github.com/$repository/releases';

class Release {
  Release(this.version, this.download, [this.notes = const []]);
  final String version;
  final Uri download;

  /// As novidades em poucas linhas.
  final List<String> notes;
}

/// Devolve a maior versão publicada (inclusive beta), se for mais nova que [current].
Future<Release?> newerRelease(String current, [http.Client? client]) async {
  // A lista, e não /releases/latest: aquele endereço ignora as versões beta.
  final response = await (client ?? http.Client())
      .get(
        Uri.parse('https://api.github.com/repos/$repository/releases?per_page=30'),
        headers: {'Accept': 'application/vnd.github+json', 'User-Agent': 'blunderlog'},
      )
      .timeout(const Duration(seconds: 20));
  if (response.statusCode != 200) throw Exception('GitHub ${response.statusCode}');
  Release? best;
  for (final item in jsonDecode(utf8.decode(response.bodyBytes)) as List) {
    final body = item as Map<String, dynamic>;
    final version = '${body['tag_name']}'.replaceFirst('v', '');
    if (body['draft'] == true || !isNewer(version, best?.version ?? current)) continue;
    // Só abrimos endereços de download deste repositório.
    for (final asset in body['assets'] as List? ?? []) {
      final url = '${(asset as Map)['browser_download_url']}';
      final download = downloadFrom(url);
      if (download != null) {
        best = Release(version, download, noteLines('${body['body'] ?? ''}'));
      }
    }
  }
  return best;
}

/// O endereço, se for mesmo um APK dos releases deste repositório. Confere depois de
/// interpretado: um ".." no meio levaria o navegador para outro lugar.
Uri? downloadFrom(String url) {
  final uri = Uri.tryParse(url);
  final wanted = '${Uri.parse(releasesPage).path}/download/';
  return uri != null &&
          uri.scheme == 'https' &&
          uri.host == 'github.com' &&
          uri.userInfo.isEmpty &&
          !uri.hasPort &&
          uri.path.startsWith(wanted) &&
          uri.path.endsWith('.apk')
      ? uri
      : null;
}

/// Só os itens da nota, sem a marcação. Depois de "## English" vêm os mesmos itens em inglês,
/// marcados com "*": as versões antigas do app só leem os de "-" e não os misturam.
List<String> noteLines(String body) {
  final parts = body.split(RegExp(r'^## English\s*$', multiLine: true));
  final chosen = english && parts.length > 1 ? parts[1] : parts[0];
  return [
    for (final line in chosen.split('\n'))
      if (line.trimLeft().startsWith('- ') || line.trimLeft().startsWith('* '))
        line.trim().substring(2).replaceAll(RegExp(r'[*`]'), ''),
  ].take(4).toList();
}

/// O que dizer antes de mandar a pessoa para o navegador.
String get installHint => tr(
  'Depois do download, toque no arquivo e confirme. Na primeira vez o Android pede para '
      'deixar o navegador instalar: é uma vez só. Suas partidas continuam no app.',
  'After the download, tap the file and confirm. The first time, Android asks you to let the '
      'browser install it: only once. Your games stay in the app.',
);

bool isNewer(String version, String current) {
  List<int> parts(String v) => [for (final p in v.split('.')) int.tryParse(p) ?? 0];
  final a = parts(version), b = parts(current);
  for (var i = 0; i < 3; i++) {
    final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}
