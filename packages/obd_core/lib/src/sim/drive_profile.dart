import 'dart:math' as math;

class SimValues {
  const SimValues({
    required this.rpm,
    required this.speed,
    required this.map,
    required this.throttle,
    required this.coolant,
    required this.intake,
    required this.timing,
    required this.load,
    required this.battery,
  });

  final double rpm;
  final double speed;
  final double map;
  final double throttle;
  final double coolant;
  final double intake;
  final double timing;
  final double load;
  final double battery;
}

/// Ciclo de 60 s de um Sandero RS: marcha lenta, arrancada (0–100 em ~8,6 s),
/// cruzeiro a 87 km/h e desaceleração.
class DriveProfile {
  DriveProfile({int seed = 7}) : _random = math.Random(seed);

  static const cycleSeconds = 60.0;

  /// km/h a cada 1000 rpm por marcha.
  static const _gearRatios = [8.0, 14.0, 20.5, 25.5, 31.0, 36.0];

  final math.Random _random;

  SimValues at(double tSeconds) {
    final t = tSeconds % cycleSeconds;
    final coolant = 92 + math.sin(tSeconds / 30);
    double speed, rpm, throttle, map, load, timing;

    if (t < 12) {
      speed = 0;
      rpm = 850 + 30 * math.sin(tSeconds * 3);
      throttle = 2;
      map = 32;
      load = 20;
      timing = 12;
    } else if (t < 30) {
      final dt = t - 12;
      speed = 115 * (1 - math.exp(-dt / 4.22));
      rpm = math.max(_rpmInGear(speed), 2200 + 600 * math.min(dt, 1));
      throttle = 86;
      map = 98;
      load = 90;
      timing = 22;
    } else if (t < 50) {
      final dt = t - 30;
      speed = 87 + 26 * math.exp(-dt / 2);
      rpm = speed * 1000 / _gearRatios[3];
      throttle = 23 + 4 * math.sin(tSeconds * 0.9);
      map = 68 + 5 * math.sin(tSeconds * 0.8);
      load = 41;
      timing = 18.5;
    } else {
      final dt = t - 50;
      speed = 87 * (1 - dt / 10);
      rpm = math.max(900, speed * 1000 / _gearRatios[3]);
      throttle = 0;
      map = 25;
      load = 10;
      timing = 30;
    }

    return SimValues(
      rpm: _noise(rpm, 15),
      speed: speed.roundToDouble(),
      map: _noise(map, 1),
      throttle: throttle,
      coolant: coolant,
      intake: 34,
      timing: timing,
      load: load,
      battery: rpm > 0 ? 14.1 : 12.5,
    );
  }

  double _rpmInGear(double speed) {
    for (final ratio in _gearRatios) {
      final rpm = speed * 1000 / ratio;
      if (rpm <= 6200) return rpm;
    }
    return speed * 1000 / _gearRatios.last;
  }

  double _noise(double value, double amplitude) => value + (_random.nextDouble() - 0.5) * 2 * amplitude;
}
