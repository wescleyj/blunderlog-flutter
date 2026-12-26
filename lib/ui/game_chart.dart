/// Curva da chance de vencer. Toque ou arraste para ver o tabuleiro em cada lance.
library;

import 'dart:math' as math;

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart' hide Move;
import 'package:flutter/material.dart';

import '../core/board.dart' show sanPt;
import '../core/l10n.dart';
import '../core/lessons.dart';
import '../core/models.dart';
import '../core/swings.dart';
import 'king.dart';
import 'theme.dart';
import 'widgets.dart';

class GameChart extends StatefulWidget {
  const GameChart(this.game, this.timeline, {super.key, this.mood, this.onErrorSeen});

  /// A reação do rei a um erro seu; sem ela, ele não aparece nos seus lances.
  final Mood Function(Move move)? mood;

  /// Um erro da pessoa que ela viu depois de tocar na curva.
  final ValueChanged<Move>? onErrorSeen;
  final Game game;
  final Timeline timeline;

  @override
  State<GameChart> createState() => _GameChartState();
}

class _GameChartState extends State<GameChart> {
  late int ply = _worst();

  int _worst() {
    final swings = widget.timeline.swings;
    if (swings.isEmpty) return widget.timeline.chance.length - 2;
    final mine = swings.where((s) => s.mine);
    return (mine.isEmpty ? swings : mine).reduce((a, b) => a.size >= b.size ? a : b).ply;
  }

  /// O toque vai à virada mais próxima; longe de todas, ao lance mais próximo.
  void _pick(double x, double width) {
    final last = widget.timeline.chance.length - 1;
    double at(int p) => (p + 1) / last * width;
    var chosen = (x / width * last - 1).round().clamp(0, last - 1);
    var near = 20.0; // folga para o dedo
    for (final swing in widget.timeline.swings) {
      final distance = (at(swing.ply) - x).abs();
      if (distance < near) {
        near = distance;
        chosen = swing.ply;
      }
    }
    _see(ply, chosen);
    if (chosen != ply) setState(() => ply = chosen);
  }

  /// Só conta depois de um toque: abrir a partida não é treinar. Vale o que estava na tela e o
  /// escolhido; quem conta não soma o mesmo erro duas vezes.
  void _see(int shown, int chosen) {
    for (final move in widget.game.moves) {
      if (move.isError && (move.ply == shown || move.ply == chosen)) {
        widget.onErrorSeen?.call(move);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final timeline = widget.timeline;
    ply = ply.clamp(0, timeline.chance.length - 2);
    final mine = widget.game.moves.where((m) => m.ply == ply).firstOrNull;
    final swing = timeline.swings.where((s) => s.ply == ply).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) => Semantics(
            label: tr(
              'Chance de vencer ao longo da partida. Toque para ver um lance.',
              'Winning chance over the game. Tap to see a move.',
            ),
            child: GestureDetector(
              key: const Key('curva'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _pick(d.localPosition.dx, box.maxWidth),
              onHorizontalDragUpdate: (d) => _pick(d.localPosition.dx, box.maxWidth),
              child: CustomPaint(
                size: Size(box.maxWidth, 90),
                painter: _Curve(
                  timeline,
                  ply,
                  MediaQuery.textScalerOf(context),
                  Theme.of(context).textTheme.labelSmall!,
                  context.colors,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (mine != null && mine.isError) ...[
          _titled(
            widget.mood?.call(mine),
            Text(
              lessons[mine.kind]!.title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 6),
          Walkthrough(key: ValueKey(ply), game: widget.game, move: mine),
        ] else
          _position(context, mine, swing),
        if (timeline.swings.isNotEmpty) const _Legend(),
      ],
    );
  }

  /// O título com o rei ao lado, acima do tabuleiro e nunca sobre ele.
  Widget _titled(Mood? mood, Widget title) => mood == null
      ? title
      : Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            KingFace(mood, height: 36),
            const SizedBox(width: 8),
            Flexible(child: title),
          ],
        );

  Widget _position(BuildContext context, Move? mine, Swing? swing) {
    final played = ply < widget.timeline.moves.length ? widget.timeline.moves[ply] : null;
    final position = mine != null ? Chess.fromSetup(Setup.parseFen(mine.fen)) : played?.pos;
    final move = mine != null ? NormalMove.fromUci(mine.uci) : played?.move;
    if (position == null || move == null) return const SizedBox.shrink();
    final fen = position.playUnchecked(move).fen;
    final number = '${ply ~/ 2 + 1}${ply.isEven ? '.' : '...'} ${sanPt(position, move)}';
    return Column(
      children: [
        if (swing != null && !swing.mine)
          _titled(
            swing.used ? Mood.content : Mood.impatient,
            Text(
              swing.used
                  ? tr('Erro do oponente: você aproveitou', "Opponent's mistake: you used it")
                  : tr(
                      'Erro do oponente: você deixou passar',
                      "Opponent's mistake: you let it pass",
                    ),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: swing.used ? context.colors.good : context.colors.warn,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, box) => StaticChessboard(
            size: math.min(
              box.maxWidth.clamp(0, 440),
              math.max(160, MediaQuery.sizeOf(context).height - 190),
            ),
            orientation: widget.game.color == 'white' ? Side.white : Side.black,
            fen: fen,
            settings: const StaticChessboardSettings(
              colorScheme: ChessboardColorScheme.green,
              enableCoordinates: true,
            ),
            shapes: {Arrow(color: brand.withValues(alpha: 0.85), orig: move.from, dest: move.to)},
          ),
        ),
        const SizedBox(height: 4),
        Text(number, style: TextStyle(color: context.colors.muted)),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(String name, Color color, {required bool round}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Transform.rotate(
          angle: round ? 0 : math.pi / 4,
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              shape: round ? BoxShape.circle : BoxShape.rectangle,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(name, style: TextStyle(color: context.colors.muted, fontSize: 12)),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 16,
        children: [
          item(tr('seu erro', 'your mistake'), context.colors.bad, round: true),
          item(tr('erro do oponente', "opponent's mistake"), context.colors.warn, round: false),
        ],
      ),
    );
  }
}

class _Curve extends CustomPainter {
  _Curve(this.timeline, this.ply, this.scaler, this.font, this.colors);
  final Palette colors;
  final Timeline timeline;
  final int ply;
  final TextScaler scaler;
  final TextStyle font;

  @override
  void paint(Canvas canvas, Size size) {
    const top = 14.0; // espaço dos nomes das fases
    final last = timeline.chance.length - 1;
    Offset point(int i) => Offset(
      i / last * size.width,
      top + 6 + (1 - timeline.chance[i] / 100) * (size.height - top - 12),
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(Corner.box)),
      Paint()..color = colors.surface,
    );
    final middle = top + 6 + (size.height - top - 12) / 2;
    canvas.drawLine(Offset(0, middle), Offset(size.width, middle), Paint()..color = colors.raised);

    var from = 0.0;
    var name = phaseNames['opening']!;
    void label(double start, double end) {
      final painter = TextPainter(
        text: TextSpan(
          text: name,
          style: font.copyWith(color: colors.muted),
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler.clamp(maxScaleFactor: 1.3),
      )..layout();
      if (painter.width < end - start) painter.paint(canvas, Offset(start + 4, 1));
    }

    for (final entry in timeline.phases.entries.toList()..sort((a, b) => a.value - b.value)) {
      final x = point(entry.value.clamp(0, last)).dx;
      label(from, x);
      for (var y = 0.0; y < size.height; y += 7) {
        canvas.drawLine(Offset(x, y), Offset(x, y + 4), Paint()..color = colors.muted);
      }
      from = x;
      name = phaseNames[entry.key]!;
    }
    label(from, size.width);

    final line = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i <= last; i++) {
      line.lineTo(point(i).dx, point(i).dy);
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(area, Paint()..color = colors.brand.withValues(alpha: 0.12));
    canvas.drawPath(
      line,
      Paint()
        ..color = colors.brand
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    final chosen = point(ply + 1);
    canvas.drawLine(
      Offset(chosen.dx, top),
      Offset(chosen.dx, size.height),
      Paint()..color = colors.text,
    );

    for (final swing in timeline.swings) {
      final at = point(swing.ply + 1);
      final radius = swing.ply == ply ? 7.0 : 5.0;
      final shape = swing.mine
          ? (Path()..addOval(Rect.fromCircle(center: at, radius: radius)))
          : (Path()
              ..moveTo(at.dx, at.dy - radius - 1)
              ..lineTo(at.dx + radius + 1, at.dy)
              ..lineTo(at.dx, at.dy + radius + 1)
              ..lineTo(at.dx - radius - 1, at.dy)
              ..close());
      canvas.drawPath(shape, Paint()..color = swing.mine ? colors.bad : colors.warn);
      canvas.drawPath(
        shape,
        Paint()
          ..color = swing.ply == ply ? colors.text : colors.surface
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_Curve old) =>
      old.ply != ply || old.timeline != timeline || old.colors != colors;
}
