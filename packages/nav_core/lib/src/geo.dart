import 'dart:math' as math;

/// Raio médio da Terra (IUGG), em metros.
const double earthRadiusMeters = 6371008.8;

/// Ponto geográfico em graus decimais (WGS84).
class GeoPoint {
  const GeoPoint({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;

  bool get isValid =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude.abs() <= 90 &&
      longitude.abs() <= 180 &&
      // (0, 0) é o valor que receptor sem fix costuma devolver.
      !(latitude == 0 && longitude == 0);

  @override
  bool operator ==(Object other) => other is GeoPoint && other.latitude == latitude && other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'GeoPoint(${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)})';
}

double _rad(double deg) => deg * math.pi / 180;
double _deg(double rad) => rad * 180 / math.pi;

/// Distância em metros pelo grande círculo (haversine).
double distanceMeters(GeoPoint a, GeoPoint b) {
  final dLat = _rad(b.latitude - a.latitude);
  final dLon = _rad(b.longitude - a.longitude);
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(_rad(a.latitude)) * math.cos(_rad(b.latitude)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * earthRadiusMeters * math.asin(math.min(1, math.sqrt(h)));
}

/// Rumo inicial de [a] para [b], em graus de 0 a 360 (0 = norte, 90 = leste).
double bearingDegrees(GeoPoint a, GeoPoint b) {
  final lat1 = _rad(a.latitude);
  final lat2 = _rad(b.latitude);
  final dLon = _rad(b.longitude - a.longitude);
  final y = math.sin(dLon) * math.cos(lat2);
  final x = math.cos(lat1) * math.sin(lat2) - math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
  return (_deg(math.atan2(y, x)) + 360) % 360;
}

/// Menor diferença entre dois rumos, de 0 a 180 graus.
double bearingDelta(double a, double b) {
  final d = ((a - b) % 360 + 360) % 360;
  return d > 180 ? 360 - d : d;
}

/// Resultado da projeção de um ponto sobre um segmento.
class SegmentProjection {
  const SegmentProjection({required this.point, required this.distanceMeters, required this.fraction});

  /// Ponto mais próximo sobre o segmento.
  final GeoPoint point;

  /// Distância perpendicular (ou até a ponta mais próxima), em metros.
  final double distanceMeters;

  /// Posição ao longo do segmento: 0 = início, 1 = fim.
  final double fraction;
}

/// Projeta [p] no segmento [a]–[b].
///
/// Usa projeção equirretangular local centrada em [p]: em segmentos de rota (dezenas a centenas de metros) o erro
/// fica abaixo de centímetros, e é muito mais barato que a fórmula esférica a cada leitura do GPS.
SegmentProjection projectOnSegment(GeoPoint p, GeoPoint a, GeoPoint b) {
  final cosLat = math.cos(_rad(p.latitude));
  double x(GeoPoint g) => _rad(g.longitude - p.longitude) * cosLat * earthRadiusMeters;
  double y(GeoPoint g) => _rad(g.latitude - p.latitude) * earthRadiusMeters;

  final ax = x(a), ay = y(a), bx = x(b), by = y(b);
  final dx = bx - ax, dy = by - ay;
  final len2 = dx * dx + dy * dy;
  // P está na origem do plano local.
  final t = len2 == 0 ? 0.0 : (((-ax) * dx + (-ay) * dy) / len2).clamp(0.0, 1.0);
  final px = ax + t * dx, py = ay + t * dy;
  final point = GeoPoint(
    latitude: a.latitude + (b.latitude - a.latitude) * t,
    longitude: a.longitude + (b.longitude - a.longitude) * t,
  );
  return SegmentProjection(point: point, distanceMeters: math.sqrt(px * px + py * py), fraction: t);
}

/// Retângulo geográfico (sul, oeste, norte, leste). Não cruza o antimeridiano: o Brasil não precisa.
class GeoBounds {
  const GeoBounds({required this.south, required this.west, required this.north, required this.east})
      : assert(south <= north),
        assert(west <= east);

  final double south;
  final double west;
  final double north;
  final double east;

  bool contains(GeoPoint p) =>
      p.latitude >= south && p.latitude <= north && p.longitude >= west && p.longitude <= east;

  GeoPoint get center => GeoPoint(latitude: (south + north) / 2, longitude: (west + east) / 2);

  @override
  String toString() => 'GeoBounds($south, $west, $north, $east)';
}
