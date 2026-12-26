/// O rei do ícone dentro das telas: grande e apagado ao fundo, ou pequeno espiando do canto.
/// Sempre parado, sem receber toque e fora da leitura de tela.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Desenha o rei na geometria do ícone: x de -15 a 15, y de -31 a 25.
class KingPainter extends CustomPainter {
  const KingPainter();

  static const size = Size(34, 60);
  static const eyesAt = 26 / 60; // altura dos olhos, a partir do topo

  @override
  void paint(Canvas canvas, Size box) {
    canvas.scale(box.width / size.width);
    canvas.translate(17, 33);
    final body = Paint()..color = text;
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
    // Curioso: olhos para o lado, uma sobrancelha levantada e a boca em "o".
    canvas.drawCircle(const Offset(-5.6, -7), 2, face);
    canvas.drawCircle(const Offset(3, -7), 2, face);
    canvas.drawLine(const Offset(-8.4, -12.6), const Offset(-3.4, -13.6), line);
    canvas.drawLine(const Offset(1.6, -11.2), const Offset(6.4, -11), line);
    canvas.drawCircle(const Offset(-1.4, -0.4), 1.7, line);
  }

  @override
  bool shouldRepaint(KingPainter old) => false;
}

Widget _king(double width, double degrees) => ExcludeSemantics(
  child: Transform.rotate(
    angle: degrees * math.pi / 180,
    child: CustomPaint(
      size: Size(width, width * KingPainter.size.height / KingPainter.size.width),
      painter: const KingPainter(),
    ),
  ),
);

/// O rei grande atrás da tela. Os olhos ficam perto do pé, onde costuma sobrar espaço.
class KingBackdrop extends StatelessWidget {
  const KingBackdrop({super.key, required this.child, this.eyes = 80});
  final Widget child;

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
                child: Opacity(opacity: opacity, child: _king(width, -16)),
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
  const KingPeek({super.key, this.edge = 16});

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
        children: [Positioned(right: -edge - _width * 0.3, bottom: 4, child: _king(_width, -24))],
      ),
    ),
  );
}
