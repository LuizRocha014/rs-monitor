import 'dart:math' as math;

import 'geo.dart';
import 'location.dart';
import 'routing.dart';

/// Diferença com sinal de [from] para [to], em graus, no menor arco (−180..180).
double signedBearingDelta(double from, double to) => ((to - from + 540) % 360) - 180;

/// Ponto a [meters] de [origin] no rumo [bearing] (esfera, suficiente para centenas de metros).
GeoPoint destinationPoint(GeoPoint origin, double bearing, double meters) {
  const r = earthRadiusMeters;
  final d = meters / r;
  final b = bearing * math.pi / 180;
  final lat1 = origin.latitude * math.pi / 180;
  final lon1 = origin.longitude * math.pi / 180;
  final lat2 = math.asin(math.sin(lat1) * math.cos(d) + math.cos(lat1) * math.sin(d) * math.cos(b));
  final lon2 = lon1 + math.atan2(math.sin(b) * math.sin(d) * math.cos(lat1), math.cos(d) - math.sin(lat1) * math.sin(lat2));
  return GeoPoint(latitude: lat2 * 180 / math.pi, longitude: ((lon2 * 180 / math.pi) + 540) % 360 - 180);
}

/// Rumo do GPS suavizado: abaixo de [minSpeedMps] o rumo do GPS é ruído e fica o último; acima, média exponencial
/// no círculo (350° → 10° gira 20°, não 340°).
class HeadingSmoother {
  HeadingSmoother({this.minSpeedMps = 1.5, this.alpha = 0.45});

  final double minSpeedMps;

  /// Peso da leitura nova (0..1). Mais alto = responde mais rápido em curva.
  final double alpha;
  double? _value;

  double? get value => _value;

  double? update(double? heading, double? speedMps) {
    if (heading == null || (speedMps ?? 0) < minSpeedMps) return _value;
    final current = _value;
    _value = current == null ? heading % 360 : (current + alpha * signedBearingDelta(current, heading)) % 360;
    if (_value! < 0) _value = _value! + 360;
    return _value;
  }

  void reset() => _value = null;
}

/// Onde a posição cai sobre a rota.
class RouteMatch {
  const RouteMatch({
    required this.point,
    required this.segment,
    required this.offRouteMeters,
    required this.bearing,
    required this.traveledMeters,
    required this.remainingMeters,
  });

  final GeoPoint point;

  /// Índice do trecho (entre os pontos [segment] e [segment]+1 da geometria).
  final int segment;
  final double offRouteMeters;

  /// Rumo da via nesse trecho.
  final double bearing;
  final double traveledMeters;
  final double remainingMeters;
}

/// Projeta posições na geometria da rota. Procura perto do último trecho casado (não pula para a pista paralela nem
/// para a volta da mesma avenida); se não achar perto, procura na rota inteira.
class RouteMatcher {
  RouteMatcher(this.route) : _cumulative = _cumulativeOf(route.geometry);

  final RouteResult route;
  final List<double> _cumulative;
  int _hint = 0;

  double get length => _cumulative.last;

  static List<double> _cumulativeOf(List<GeoPoint> g) {
    final out = List<double>.filled(g.length, 0);
    for (var i = 1; i < g.length; i++) {
      out[i] = out[i - 1] + distanceMeters(g[i - 1], g[i]);
    }
    return out;
  }

  RouteMatch match(GeoPoint p, {double windowMeters = 600}) {
    final g = route.geometry;
    final start = math.max(0, _hint - 2);
    var best = _bestIn(p, start, g.length - 1, maxAhead: _cumulative[start] + windowMeters);
    if (best == null || best.offRouteMeters > 60) {
      final global = _bestIn(p, 0, g.length - 1);
      if (global != null && (best == null || global.offRouteMeters < best.offRouteMeters)) best = global;
    }
    _hint = best!.segment;
    return best;
  }

  RouteMatch? _bestIn(GeoPoint p, int from, int toExclusive, {double? maxAhead}) {
    final g = route.geometry;
    RouteMatch? best;
    for (var i = from; i < toExclusive; i++) {
      if (maxAhead != null && _cumulative[i] > maxAhead) break;
      final proj = projectOnSegment(p, g[i], g[i + 1]);
      if (best != null && proj.distanceMeters >= best.offRouteMeters) continue;
      final segLen = _cumulative[i + 1] - _cumulative[i];
      final traveled = _cumulative[i] + segLen * proj.fraction;
      best = RouteMatch(
        point: proj.point,
        segment: i,
        offRouteMeters: proj.distanceMeters,
        bearing: bearingDegrees(g[i], g[i + 1]),
        traveledMeters: traveled,
        remainingMeters: length - traveled,
      );
    }
    return best;
  }

  /// Ponto e rumo a [meters] adiante de [from] pela rota (para no fim).
  (GeoPoint, double) advance(RouteMatch from, double meters) {
    final g = route.geometry;
    final target = math.min(length, from.traveledMeters + math.max(0, meters));
    var i = from.segment;
    while (i < g.length - 2 && _cumulative[i + 1] < target) {
      i++;
    }
    final segLen = _cumulative[i + 1] - _cumulative[i];
    final t = segLen == 0 ? 0.0 : ((target - _cumulative[i]) / segLen).clamp(0.0, 1.0);
    final a = g[i], b = g[i + 1];
    return (
      GeoPoint(
        latitude: a.latitude + (b.latitude - a.latitude) * t,
        longitude: a.longitude + (b.longitude - a.longitude) * t,
      ),
      bearingDegrees(a, b),
    );
  }
}

/// Pose do veículo para desenhar: já suavizada, colada na rota e prevista entre leituras do GPS.
class VehiclePose {
  const VehiclePose({
    required this.position,
    required this.bearing,
    required this.speedMps,
    required this.accuracyMeters,
    required this.onRoute,
    required this.predictedMs,
  });

  final GeoPoint position;
  final double bearing;
  final double speedMps;
  final double accuracyMeters;

  /// Colada na geometria da rota ativa.
  final bool onRoute;

  /// Quanto tempo à frente da última leitura do GPS (0 = a própria leitura).
  final int predictedMs;
}

/// Prevê a posição entre as leituras do GPS (1 Hz) andando pela velocidade: ao longo da rota quando a leitura cai
/// nela, senão em linha reta pelo rumo. Assim quem desenha recebe poses a 5 Hz e anima entre elas sem saltos.
class PosePredictor {
  PosePredictor({this.maxPredict = const Duration(milliseconds: 2500), this.snapMeters = 25});

  /// Além disso para de avançar (GPS sumiu: melhor parar que inventar estrada).
  final Duration maxPredict;

  /// Distância máxima da via para colar na rota (soma-se à precisão da leitura, até 40 m).
  final double snapMeters;

  VehiclePose? pose({
    required VehicleLocation? fix,
    required double heading,
    required DateTime now,
    double? speedMps,
    RouteMatcher? route,
  }) {
    if (fix == null) return null;
    var dtMs = now.difference(fix.timestamp).inMilliseconds;
    dtMs = dtMs.clamp(0, maxPredict.inMilliseconds);
    final v = math.max(0.0, speedMps ?? fix.speedMps ?? 0);
    final moving = v >= 1.0;
    final ahead = moving ? v * dtMs / 1000 : 0.0;

    if (route != null && route.route.geometry.length >= 2) {
      final m = route.match(fix.position);
      final limit = math.min(40.0, snapMeters + fix.accuracyMeters * 0.5);
      if (m.offRouteMeters <= limit) {
        final (p, b) = route.advance(m, ahead);
        // Parado, mantém o rumo do carro (a via pode ter outro sentido no trecho seguinte).
        return VehiclePose(
          position: p,
          bearing: moving ? b : heading,
          speedMps: v,
          accuracyMeters: fix.accuracyMeters,
          onRoute: true,
          predictedMs: dtMs,
        );
      }
    }
    return VehiclePose(
      position: ahead > 0 ? destinationPoint(fix.position, heading, ahead) : fix.position,
      bearing: heading,
      speedMps: v,
      accuracyMeters: fix.accuracyMeters,
      onRoute: false,
      predictedMs: dtMs,
    );
  }
}

/// Zoom de navegação pela velocidade: perto na cidade, mais aberto na estrada.
double autoZoomForSpeed(double speedKmh) {
  const stops = [(0.0, 17.0), (30.0, 16.6), (50.0, 16.2), (80.0, 15.5), (110.0, 14.9), (140.0, 14.4)];
  if (speedKmh <= stops.first.$1) return stops.first.$2;
  for (var i = 1; i < stops.length; i++) {
    final (s1, z1) = stops[i];
    if (speedKmh <= s1) {
      final (s0, z0) = stops[i - 1];
      return z0 + (z1 - z0) * (speedKmh - s0) / (s1 - s0);
    }
  }
  return stops.last.$2;
}
