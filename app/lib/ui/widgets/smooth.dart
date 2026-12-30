import 'package:flutter/widgets.dart';
import 'package:obd_core/obd_core.dart';

/// Anima de um valor ao próximo. A ECU entrega 2–5 leituras/s; sem isso o número "pula".
/// [duration] deve ficar perto do intervalo entre leituras, para a animação emendar na próxima.
class Smooth extends StatelessWidget {
  const Smooth({super.key, required this.value, required this.builder, this.duration = const Duration(milliseconds: 250)});

  final double? value;
  final Duration duration;
  final Widget Function(BuildContext context, double? value) builder;

  @override
  Widget build(BuildContext context) {
    final target = value;
    if (target == null) return builder(context, null);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: target),
      duration: duration,
      curve: Curves.linear,
      builder: (context, v, _) => builder(context, v),
    );
  }
}

/// Intervalo entre leituras do sensor (limitado a 120–700 ms).
Duration smoothDuration(SensorStatus? status) {
  final hz = status?.realHz ?? 0;
  if (hz <= 0) return const Duration(milliseconds: 300);
  return Duration(milliseconds: (1000 / hz).clamp(120, 700).round());
}
