/// O rei do ícone, mascote do app: apagado ao fundo, espiando do canto ou reagindo perto do
/// tabuleiro. Sempre parado, sem receber toque e fora da leitura de tela.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/insights.dart';
import '../core/models.dart';
import 'theme.dart';

/// Os humores, na mesma geometria e no mesmo traço do rei do widget.
enum Mood { curious, surprised, suspicious, annoyed, content, radiant, waiting, impatient }

/// A reação a um erro seu, pelo que o histórico diz dele: superado que voltou (meio bravo), tipo
/// que já tinha acontecido (desconfiado) ou novidade (surpreso).
Mood moodFor(Insights insights, Game game, Move move) {
  if (insights.states[move.position]?.relapse ?? false) return Mood.annoyed;
  final happened = insights.games.any(
    (g) =>
        g.playedAt.isBefore(game.playedAt) && g.moves.any((m) => m.isError && m.kind == move.kind),
  );
  return happened ? Mood.suspicious : Mood.surprised;
}

/// Desenha o rei na geometria do ícone: x de -15 a 15, y de -31 a 25.
class KingPainter extends CustomPainter {
  const KingPainter([this.mood = Mood.curious]);
  final Mood mood;

  static const size = Size(34, 60);
  static const eyesAt = 26 / 60; // altura dos olhos, a partir do topo

  @override
  void paint(Canvas canvas, Size box) {
    canvas.scale(box.width / size.width);
    canvas.translate(17, 33);
    // Meio bravo, ele esquenta um pouco, como no widget.
    final body = Paint()..color = mood == Mood.annoyed ? const Color(0xffffab9f) : text;
    final face = Paint()..color = background;
    final line = Paint()
      ..color = background
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.7;
    // Um caminho só, para os braços da cruz não se somarem quando o rei está apagado.
    canvas.drawPath(
      Path()..addPolygon(const [
        Offset(-2.7, -31),
        Offset(2.7, -31),
        Offset(2.7, -26),
        Offset(7.7, -26),
        Offset(7.7, -20.6),
        Offset(2.7, -20.6),
        Offset(2.7, -14.6),
        Offset(-2.7, -14.6),
        Offset(-2.7, -20.6),
        Offset(-7.7, -20.6),
        Offset(-7.7, -26),
        Offset(-2.7, -26),
      ], true),
      body,
    );
    canvas.drawPath(
      Path()
        ..moveTo(-13, -13)
        ..quadraticBezierTo(0, -19.5, 13, -13)
        ..lineTo(7.5, 10)
        ..lineTo(-7.5, 10)
        ..close(),
      body,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-11, 10, 22, 5), const Radius.circular(2)),
      body,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-15, 17, 30, 8), const Radius.circular(2.5)),
      body,
    );
    void eyes(double y, {double radius = 1.9, double shift = 0}) {
      canvas.drawCircle(Offset(-4.3 + shift, y), radius, face);
      canvas.drawCircle(Offset(4.3 + shift, y), radius, face);
    }

    void stroke(double x1, double y1, double x2, double y2) =>
        canvas.drawLine(Offset(x1, y1), Offset(x2, y2), line);
    void curve(double x, double y, double dx, double bend) => canvas.drawPath(
      Path()
        ..moveTo(x, y)
        ..relativeQuadraticBezierTo(dx / 2, bend, dx, 0),
      line,
    );

    switch (mood) {
      case Mood.curious: // olhos para o lado, sobrancelha levantada e boca em "o"
        eyes(-7, radius: 2, shift: -1.3);
        stroke(-8.4, -12.6, -3.4, -13.6);
        stroke(1.6, -11.2, 6.4, -11);
        canvas.drawCircle(const Offset(-1.4, -0.4), 1.7, line);
      case Mood.surprised:
        eyes(-6.5, radius: 2.4);
        curve(-6.6, -11.6, 4.6, -2.4);
        curve(2, -11.6, 4.6, -2.4);
        canvas.drawCircle(const Offset(0, 1), 2.4, face);
      case Mood.suspicious: // pálpebras a meio e olhar de lado
        eyes(-6, radius: 1.6, shift: 1.2);
        stroke(-6.8, -7.8, -1.8, -7.8);
        stroke(1.8, -7.8, 6.8, -7.8);
        stroke(-7, -10.8, -2, -10.4);
        stroke(2, -12.4, 7, -13.6);
        stroke(-3, 1.6, 3, 0.2);
      case Mood.annoyed:
        eyes(-6);
        stroke(-7.6, -11.6, -1.8, -8.8);
        stroke(7.6, -11.6, 1.8, -8.8);
        curve(-4, 1.6, 8, -3.4);
      case Mood.content:
        eyes(-7);
        curve(-4.2, -1.4, 8.4, 4);
      case Mood.radiant:
        curve(-6.6, -7.4, 4.2, -2.6);
        curve(2.4, -7.4, 4.2, -2.6);
        canvas.drawPath(
          Path()
            ..moveTo(-5, -2.6)
            ..lineTo(5, -2.6)
            ..quadraticBezierTo(4, 3.8, 0, 3.8)
            ..quadraticBezierTo(-4, 3.8, -5, -2.6),
          face,
        );
      case Mood.waiting:
        eyes(-7);
        stroke(-2.6, 0, 2.6, 0);
      case Mood.impatient:
        eyes(-6.4, shift: 1.4);
        stroke(-7, -11.4, -2, -10.8);
        stroke(2, -12.6, 7, -13.8);
        curve(-3, 0.8, 6, -1.4);
    }
  }

  @override
  bool shouldRepaint(KingPainter old) => old.mood != mood;
}

Widget _king(double width, double degrees, [Mood mood = Mood.curious]) => ExcludeSemantics(
  child: Transform.rotate(
    angle: degrees * math.pi / 180,
    child: CustomPaint(
      size: Size(width, width * KingPainter.size.height / KingPainter.size.width),
      painter: KingPainter(mood),
    ),
  ),
);

/// O rei grande atrás da tela. Os olhos ficam perto do pé, onde costuma sobrar espaço.
class KingBackdrop extends StatelessWidget {
  const KingBackdrop({
    super.key,
    required this.child,
    this.eyes = 80,
    this.mood = Mood.curious,
    this.show = true,
  });
  final Widget child;
  final Mood mood;

  /// Some sem mexer na árvore, para quem está por cima não perder o estado.
  final bool show;

  /// Distância dos olhos até o pé da tela.
  final double eyes;

  static const opacity = 0.07;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = math.min(220.0, box.maxHeight * 0.45);
      final height = width * KingPainter.size.height / KingPainter.size.width;
      return Stack(
        children: [
          Positioned(
            right: -width * 0.1,
            bottom: eyes - height * (1 - KingPainter.eyesAt),
            child: IgnorePointer(
              child: RepaintBoundary(
                // No alto contraste nada fica atrás do texto.
                child: Opacity(
                  opacity: show && !context.colors.high ? opacity : 0,
                  child: _king(width, -16, mood),
                ),
              ),
            ),
          ),
          Positioned.fill(child: child),
        ],
      );
    },
  );
}

/// O rei pequeno entrando pela borda direita, numa faixa só dele: nunca sobre texto ou botão.
class KingPeek extends StatelessWidget {
  const KingPeek({super.key, this.edge = 16, this.mood = Mood.curious});
  final Mood mood;

  /// Margem da lista, para o rei encostar na borda da tela.
  final double edge;

  static const height = 136.0;
  static const _width = 66.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: IgnorePointer(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(right: -edge - _width * 0.3, bottom: 4, child: _king(_width, -24, mood)),
        ],
      ),
    ),
  );
}

/// O rei inteiro e pequeno, ao lado de um título: a reação diz o que o texto não precisa dizer.
class KingFace extends StatelessWidget {
  const KingFace(this.mood, {super.key, this.height = 56});
  final Mood mood;
  final double height;

  static const _tilt = {Mood.surprised: -6.0, Mood.suspicious: 8.0, Mood.annoyed: 14.0};

  @override
  Widget build(BuildContext context) => SizedBox(
    width: height * 0.75,
    height: height,
    child: Center(
      child: _king(
        height * 0.9 * KingPainter.size.width / KingPainter.size.height,
        _tilt[mood] ?? 0,
        mood,
      ),
    ),
  );
}
