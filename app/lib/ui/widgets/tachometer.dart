import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Conta-giros de 270°, de 0 a 8 mil rpm, com faixa vermelha a partir do corte.
class Tachometer extends StatelessWidget {
  const Tachometer({
    super.key,
    required this.size,
    required this.rpm,
    required this.redline,
    required this.accent,
    this.stroke = 14,
    this.duration = const Duration(milliseconds: 200),
    this.child,
  });

  final double size;
  final double rpm;
  final int redline;
  final Color accent;
  final double stroke;

  /// Tempo para o arco ir de uma leitura à próxima.
  final Duration duration;
  final Widget? child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: rpm),
          duration: duration,
          child: child,
          builder: (context, value, child) => RepaintBoundary(
            child: CustomPaint(
              painter: _TachometerPainter(rpm: value, redline: redline, accent: accent, stroke: stroke),
              child: child,
            ),
          ),
        ),
      );
}

class _TachometerPainter extends CustomPainter {
  _TachometerPainter({required this.rpm, required this.redline, required this.accent, required this.stroke});

  static const maxRpm = 8000.0;
  static const startAngle = 135 * math.pi / 180;
  static const sweep = 270 * math.pi / 180;

  final double rpm;
  final int redline;
  final Color accent;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final scale = side / 318;
    final center = size.center(Offset.zero);
    final radius = side / 2 - stroke / 2 - 4;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final fraction = (rpm / maxRpm).clamp(0.0, 1.0);
    final redFraction = redline / maxRpm;

    Paint arc(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    canvas.drawArc(rect, startAngle, sweep, false, arc(RsColors.track));
    canvas.drawArc(rect, startAngle + sweep * redFraction, sweep * (1 - redFraction), false, arc(RsColors.redZone));
    if (fraction > 0) {
      canvas.drawArc(rect, startAngle, sweep * fraction, false, arc(rpm >= redline ? RsColors.danger : accent));
    }

    for (var i = 0; i <= 16; i++) {
      final value = i * 500.0;
      final angle = startAngle + sweep * value / maxRpm;
      final major = i.isEven;
      final r1 = radius - stroke / 2 - 6 * scale;
      final r2 = r1 - (major ? 14 : 7) * scale;
      final inRed = value >= redline;
      final dir = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + dir * r1,
        center + dir * r2,
        Paint()
          ..color = inRed ? RsColors.danger : (major ? RsColors.text2 : const Color(0xFF3A4756))
          ..strokeWidth = (major ? 3 : 2) * scale.clamp(1.0, 1.6)
          ..strokeCap = StrokeCap.round,
      );
      if (major) {
        final painter = TextPainter(
          text: TextSpan(
            text: '${i ~/ 2}',
            style: RsText.number(17 * scale, color: inRed ? const Color(0xFFFF6B5C) : RsColors.text2, weight: FontWeight.w600),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final pos = center + dir * (r2 - 16 * scale);
        painter.paint(canvas, pos - Offset(painter.width / 2, painter.height / 2));
      }
    }
  }

  @override
  bool shouldRepaint(_TachometerPainter old) =>
      old.rpm != rpm || old.redline != redline || old.accent != accent || old.stroke != stroke;
}
