import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:obd_core/obd_core.dart';

import '../theme.dart';

class ChartSeries {
  const ChartSeries({required this.samples, required this.color, required this.min, required this.max, this.dashed = false, this.width = 2.5});

  final List<Sample> samples;
  final Color color;
  final double min;
  final double max;
  final bool dashed;
  final double width;
}

/// Gráfico de linha simples, desenhado à mão: no máximo um ponto por pixel.
class LineChart extends StatelessWidget {
  const LineChart({
    super.key,
    required this.series,
    required this.fromMs,
    required this.toMs,
    this.height = 110,
    this.gridLines = 3,
    this.threshold,
    this.semanticsLabel,
  });

  final List<ChartSeries> series;
  final int fromMs;
  final int toMs;
  final double height;
  final int gridLines;

  /// Linha tracejada de limite (corte de giro), em fração da altura (0 = base).
  final double? threshold;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) => Semantics(
        label: semanticsLabel,
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: RepaintBoundary(
            child: CustomPaint(painter: _LinePainter(series, fromMs, toMs, gridLines, threshold)),
          ),
        ),
      );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.series, this.fromMs, this.toMs, this.gridLines, this.threshold);

  final List<ChartSeries> series;
  final int fromMs;
  final int toMs;
  final int gridLines;
  final double? threshold;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = RsColors.border
      ..strokeWidth = 1;
    for (var i = 1; i <= gridLines; i++) {
      final y = size.height * i / (gridLines + 1);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (threshold != null) {
      final y = size.height * (1 - threshold!);
      _dashed(canvas, Path()..moveTo(0, y)..lineTo(size.width, y), Paint()
        ..color = RsColors.danger
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke, 4, 4);
    }

    final span = (toMs - fromMs).clamp(1, 1 << 31);
    for (final s in series) {
      if (s.samples.length < 2) continue;
      final path = Path();
      var lastX = -1.0;
      var first = true;
      for (final sample in s.samples) {
        final x = (sample.tMs - fromMs) / span * size.width;
        if (x - lastX < 1 && !first) continue;
        lastX = x;
        final y = size.height - ((sample.value - s.min) / (s.max - s.min)).clamp(0.0, 1.0) * size.height;
        if (first) {
          path.moveTo(x, y);
          first = false;
        } else {
          path.lineTo(x, y);
        }
      }
      final paint = Paint()
        ..color = s.color
        ..strokeWidth = s.width
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round;
      if (s.dashed) {
        _dashed(canvas, path, paint, 6, 3);
      } else {
        canvas.drawPath(path, paint);
      }
    }
  }

  void _dashed(Canvas canvas, Path path, Paint paint, double dash, double gap) {
    for (final ui.PathMetric metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => true;
}
