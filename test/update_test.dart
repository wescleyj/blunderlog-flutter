import 'dart:convert';

import 'package:blunderlog/core/update.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

String apk(String v) => '$releasesPage/download/v$v/blunderlog-$v.apk';

Map<String, dynamic> release(String v, {String? url, bool draft = false}) => {
  'tag_name': 'v$v',
  'draft': draft,
  'prerelease': v.startsWith('0.'),
  'assets': [
    {'browser_download_url': url ?? apk(v)},
  ],
};

http.Client github(List<Map<String, dynamic>> list) =>
    MockClient((_) async => http.Response(jsonEncode(list), 200));

void main() {
  test('pega a maior versão, comparando números e contando as beta', () async {
    final found = await newerRelease('0.9.0', github([release('0.9.9'), release('0.9.10')]));
    expect((found!.version, '${found.download}'), ('0.9.10', apk('0.9.10')));
  });

  test('mesma versão, versão velha, rascunho ou nenhum release: nada a fazer', () async {
    expect(await newerRelease('0.2.0', github([release('0.2.0')])), isNull);
    expect(await newerRelease('1.0.0', github([release('0.2.0')])), isNull);
    expect(await newerRelease('0.1.0', github([release('0.2.0', draft: true)])), isNull);
    expect(await newerRelease('0.1.0', github([])), isNull);
  });

  test('endereço de outro lugar não é oferecido', () async {
    final found = await newerRelease(
      '0.1.0',
      github([release('0.2.0', url: 'https://exemplo.invalid/a.apk')]),
    );
    expect(found, isNull);
  });

  test('só aceita APK dos releases deste repositório', () {
    const base = 'https://github.com/wescleyj/blunderlog-flutter/releases/download';
    expect(downloadFrom('$base/v1.0.0/app.apk'), isNotNull);
    for (final url in [
      '$base/../../../../outro/app/releases/download/v1/app.apk',
      '$base/%2e%2e/%2e%2e/%2e%2e/%2e%2e/outro/app.apk',
      'http://github.com/wescleyj/blunderlog-flutter/releases/download/v1/app.apk',
      'https://github.com.exemplo.com/wescleyj/blunderlog-flutter/releases/download/v1/a.apk',
      'https://eu@github.com/wescleyj/blunderlog-flutter/releases/download/v1/app.apk',
      '$base/v1.0.0/app.exe',
      'nada',
    ]) {
      expect(downloadFrom(url), isNull, reason: url);
    }
  });
}
