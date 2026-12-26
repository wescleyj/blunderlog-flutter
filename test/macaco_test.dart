/// Toques, arrastos, voltar, sair do app e virar a tela ao acaso. Semente fixa: reproduzível.
/// Mais passos e sementes: MACACO_SEMENTES=50 flutter test test/macaco_test.dart
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:blunderlog/core/chesscom.dart';
import 'package:blunderlog/core/king_widget.dart';
import 'package:blunderlog/core/library.dart';
import 'package:blunderlog/core/lichess.dart';
import 'package:blunderlog/core/update.dart';
import 'package:blunderlog/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/data.dart';
import 'support/fake_engine.dart';

final seeds = int.parse(Platform.environment['MACACO_SEMENTES'] ?? '4');

ChessCom flakyApi(Random random) => ChessCom(
  MockClient((request) async {
    final roll = random.nextInt(10);
    if (roll == 0) return http.Response('', 500);
    if (roll == 1) return http.Response('', 429);
    if (roll == 2) return http.Response('<html>sem rede</html>', 200);
    if (roll == 3) throw const SocketException('sem rede');
    if (request.url.path.contains('ninguem')) return http.Response('', 404);
    if (request.url.path.endsWith('/archives')) {
      return http.Response(
        jsonEncode({
          'archives': ['https://api.chess.com/pub/player/aluno/games/2026/11'],
        }),
        200,
      );
    }
    return http.Response(
      jsonEncode({
        'games': [
          for (var n = 0; n < 4; n++)
            rawGame({'uuid': 'novo-$n', 'end_time': 1800000000 + n * 1000}),
        ],
      }),
      200,
    );
  }),
  Duration.zero,
);

/// O Lichess falha do mesmo jeito e, quando responde, traz uma partida.
Lichess flakyLichess(Random random) => Lichess(
  MockClient((request) async {
    final roll = random.nextInt(8);
    if (roll == 0) return http.Response('', 500);
    if (roll == 1) return http.Response('', 429);
    if (roll == 2) return http.Response('<html>sem rede</html>', 200);
    if (roll == 3) throw const SocketException('sem rede');
    if (request.url.path.endsWith('/ninguem')) return http.Response('', 404);
    return http.Response(
      jsonEncode({
        'id': 'abcd1234',
        'variant': 'standard',
        'status': 'mate',
        'winner': 'white',
        'lastMoveAt': 1800000500000,
        'players': {
          'white': {
            'user': {'name': request.url.pathSegments.last},
          },
          'black': {
            'user': {'name': 'rival'},
          },
        },
        'pgn': samplePgn,
      }),
      200,
    );
  }),
);

const screens = [Size(360, 640), Size(640, 360), Size(320, 480), Size(800, 1280), Size(915, 412)];

void main() {
  for (var seed = 0; seed < seeds; seed++) {
    testWidgets('macaco, semente $seed', (tester) async {
      final random = Random(seed);
      final folder = Directory.systemTemp.createTempSync('macaco');
      addTearDown(() => folder.deleteSync(recursive: true));
      Directory('${folder.path}/partidas/aluno').createSync(recursive: true);
      tester.view.physicalSize = screens.first;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final library = Library(
        folder,
        startEngine: FakeChannel.start,
        chessCom: flakyApi(random),
        lichessApi: flakyLichess(random),
      );
      library.username = 'aluno';
      if (seed % 4 == 0) {
        library.lichess = 'aluno';
        Directory('${folder.path}/partidas/lichess~aluno').createSync();
      }
      // O lado Android do widget: aceita fixar ou não, e às vezes o app abre por um toque nele.
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        kingChannel,
        (call) async => switch (call.method) {
          'canPin' || 'takeLaunch' => random.nextBool(),
          _ => null,
        },
      );
      addTearDown(() => messenger.setMockMethodCallHandler(kingChannel, null));
      for (var n = 0; n < 6; n++) {
        library.addForTest(played(n, n.isEven));
      }
      // Nas sementes ímpares, o aviso de versão nova aparece no meio da bagunça.
      final release = Release('9.0.0', Uri.parse(releasesPage), ['Uma novidade']);
      await tester.pumpWidget(
        BlunderlogApp(
          library,
          // A cada três sementes, é a primeira entrada: o tutorial abre por cima.
          tutorial: seed % 3 == 0 ? File('${folder.path}/tutorial_visto') : null,
          update: seed.isOdd
              ? (skipped: File('${folder.path}/adiada'), find: () async => release)
              : null,
        ),
      );

      final trail = <String>[];
      final stacks = <String>[];
      final old = FlutterError.onError;
      FlutterError.onError = (details) {
        stacks.add(
          '${details.exception}\n${details.stack.toString().split('\n').where((l) => l.contains('blunderlog')).take(6).join('\n')}',
        );
        old?.call(details);
      };
      Future<void> wait() async {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 3)));
        await tester.pump(Duration(milliseconds: [0, 16, 120, 600][random.nextInt(4)]));
      }

      // Só os centros que de fato recebem o toque naquele ponto.
      List<Offset> visible(Type type) {
        final size = tester.view.physicalSize;
        final points = <Offset>[];
        for (final element in find.byType(type).evaluate()) {
          final box = element.renderObject;
          if (box is! RenderBox || !box.hasSize || !box.attached) continue;
          final center = box.localToGlobal(box.size.center(Offset.zero));
          if ((Offset.zero & size).contains(center)) points.add(center);
        }
        return points;
      }

      Future<void> tapOneOf(Type type) async {
        final points = visible(type);
        if (points.isEmpty) return;
        final at = points[random.nextInt(points.length)];
        trail.add('toque $type em $at');
        await tester.tapAt(at);
        if (random.nextInt(5) == 0) await tester.tapAt(at);
      }

      Offset point() {
        final size = tester.view.physicalSize;
        return Offset(random.nextDouble() * size.width, random.nextDouble() * size.height);
      }

      const types = [
        InkWell,
        NavigationDestination,
        FilledButton,
        TextButton,
        IconButton,
        OutlinedButton,
        ChoiceChip,
        ExpansionTile,
        ListTile,
        SwitchListTile,
        Card,
      ];
      for (var step = 0; step < 350; step++) {
        final action = random.nextInt(21);
        try {
          switch (action) {
            case < 9:
              await tapOneOf(types[random.nextInt(types.length)]);
            case 9 || 10 || 11:
              final from = point(), to = point();
              trail.add('arrasto $from -> $to');
              await tester.dragFrom(from, to - from);
            case 12:
              final a = await tester.startGesture(point());
              final b = await tester.startGesture(point());
              await a.up();
              await b.up();
              trail.add('dois dedos');
            case 13:
              trail.add('voltar');
              // No aparelho sempre há um quadro entre abrir uma tela e o voltar chegar.
              await tester.pump();
              await tester.binding.handlePopRoute();
            case 14:
              final screen = screens[random.nextInt(screens.length)];
              trail.add('tela $screen');
              tester.view.physicalSize = screen;
            case 15:
              trail.add('sair e voltar');
              // O Android passa por todos os estados, nesta ordem.
              for (final state in [
                AppLifecycleState.inactive,
                AppLifecycleState.hidden,
                AppLifecycleState.paused,
                AppLifecycleState.hidden,
                AppLifecycleState.inactive,
                AppLifecycleState.resumed,
              ]) {
                tester.binding.handleAppLifecycleStateChanged(state);
              }
            case 16:
              // Até 1.8: acima disso a fonte quadrada dos testes, bem mais larga que a do
              // aparelho, estoura o aviso padrão do Flutter em menos de 1 pixel.
              final scale = [0.85, 1.0, 1.5, 1.8][random.nextInt(4)];
              trail.add('letra $scale');
              tester.platformDispatcher.textScaleFactorTestValue = scale;
            case 17:
              if (find.byType(TextField).evaluate().isNotEmpty) {
                final text = [
                  '',
                  'ninguem',
                  'outro',
                  '../..',
                  'a' * 25,
                  '   ',
                  'ALUNO',
                  'ç😀',
                ][random.nextInt(8)];
                trail.add('digita $text');
                final fields = find.byType(TextField);
                await tester.showKeyboard(fields.at(random.nextInt(fields.evaluate().length)));
                tester.testTextInput.enterText(text);
                await tester.testTextInput.receiveAction(TextInputAction.go);
              }
            case 18:
              trail.add('toque no widget');
              await messenger.handlePlatformMessage(
                kingChannel.name,
                const StandardMethodCodec().encodeMethodCall(const MethodCall('open')),
                (_) {},
              );
            default:
              await tapOneOf(InkWell);
          }
        } catch (error) {
          fail('passo $step: $error\n${trail.reversed.take(8).join('\n')}');
        }
        await wait();
        final error = tester.takeException();
        if (error != null) {
          FlutterError.onError = old;
          if (error is Error) print(error.stackTrace);
          print(stacks.join('\n---\n'));
          fail('passo $step: $error\n${trail.reversed.take(8).join('\n')}');
        }
      }
      // A fila tem de terminar: se não terminar, algo ficou preso.
      for (var i = 0; i < 2000 && (library.analysing || library.importing); i++) {
        await wait();
      }
      expect((library.analysing, library.importing), (false, false), reason: trail.join('\n'));
      // Deixa vencer os relógios de rede que sobraram.
      await tester.pump(const Duration(minutes: 2));
      FlutterError.onError = old;
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = screens.first;
    });
  }
}
