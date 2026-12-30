import 'telemetry_buffer.dart';

/// Quantos dos [count] segmentos acendem. Começam [span] rpm antes do corte.
int litSegments(double rpm, {required int redline, int span = 2500, int count = 10}) {
  final start = redline - span;
  if (rpm <= start) return 0;
  return ((rpm - start) / span * count).ceil().clamp(0, count);
}

/// Projeta o valor para [nowMs] com as duas últimas amostras, no máximo [maxAheadMs] à frente.
/// Compensa o atraso da RPM lida a ~5 Hz nas luzes de troca.
double? extrapolate(List<Sample> lastTwo, int nowMs, {int maxAheadMs = 150}) {
  if (lastTwo.isEmpty) return null;
  final b = lastTwo.last;
  if (lastTwo.length < 2) return b.value;
  final a = lastTwo.first;
  final dt = b.tMs - a.tMs;
  if (dt <= 0) return b.value;
  final ahead = (nowMs - b.tMs).clamp(0, maxAheadMs);
  return b.value + (b.value - a.value) / dt * ahead;
}
