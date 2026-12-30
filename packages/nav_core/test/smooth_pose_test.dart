import 'package:nav_core/nav_core.dart';
import 'package:test/test.dart';

GeoPoint p(double lat, double lon) => GeoPoint(latitude: lat, longitude: lon);

RouteResult route(List<GeoPoint> g) => RouteResult(
      geometry: g,
      distanceMeters: 0,
      durationSeconds: 0,
      engine: 't',
      calculatedAt: DateTime.utc(2026),
    );

void main() {
  const start = GeoPoint(latitude: -22.3246, longitude: -49.0731);

  group('rumo suavizado', () {
    test('menor arco entre 350° e 10°', () {
      expect(signedBearingDelta(350, 10), 20);
      expect(signedBearingDelta(10, 350), -20);
      final s = HeadingSmoother(alpha: 0.5);
      s.update(350, 10);
      expect(s.update(10, 10), closeTo(0, 1e-9));
    });

    test('parado não gira: o rumo do GPS é ruído', () {
      final s = HeadingSmoother();
      s.update(90, 10);
      expect(s.update(270, 0.3), 90);
      expect(s.update(null, 10), 90);
    });

    test('converge para o rumo novo em poucas leituras', () {
      final s = HeadingSmoother(alpha: 0.45);
      s.update(0, 10);
      double? v;
      for (var i = 0; i < 6; i++) {
        v = s.update(90, 10);
      }
      expect(v, closeTo(90, 3));
    });
  });

  test('ponto adiante pelo rumo: 100 m para o leste', () {
    final q = destinationPoint(start, 90, 100);
    expect(distanceMeters(start, q), closeTo(100, 0.5));
    expect(bearingDegrees(start, q), closeTo(90, 0.5));
  });

  group('rota', () {
    // L: 500 m para o leste e depois 500 m para o sul.
    final corner = destinationPoint(start, 90, 500);
    final end = destinationPoint(corner, 180, 500);
    final r = route([start, corner, end]);

    test('casa a posição na via, com o rumo do trecho e o que falta', () {
      final m = RouteMatcher(r);
      final near = destinationPoint(destinationPoint(start, 90, 200), 0, 8); // 8 m ao norte da via
      final hit = m.match(near);
      expect(hit.offRouteMeters, closeTo(8, 0.5));
      expect(hit.bearing, closeTo(90, 1));
      expect(hit.traveledMeters, closeTo(200, 1));
      expect(hit.remainingMeters, closeTo(800, 2));
    });

    test('avançar dobra a esquina seguindo a via', () {
      final m = RouteMatcher(r);
      final hit = m.match(destinationPoint(start, 90, 450));
      final (q, b) = m.advance(hit, 100); // 50 m até a esquina + 50 m para o sul
      expect(distanceMeters(q, destinationPoint(corner, 180, 50)), lessThan(1));
      expect(b, closeTo(180, 1));
    });

    test('previsão: entre leituras anda pela rota com a velocidade', () {
      final m = RouteMatcher(r);
      final t0 = DateTime.utc(2026, 11, 6, 12);
      final fix = VehicleLocation(position: start, accuracyMeters: 5, timestamp: t0, speedMps: 20, headingDegrees: 90);
      final pose = PosePredictor().pose(fix: fix, heading: 90, now: t0.add(const Duration(milliseconds: 500)), route: m)!;
      expect(pose.onRoute, isTrue);
      expect(pose.predictedMs, 500);
      expect(distanceMeters(start, pose.position), closeTo(10, 0.5)); // 20 m/s × 0,5 s
    });

    test('previsão para depois do limite (GPS sumiu) e fora da rota segue o rumo', () {
      final t0 = DateTime.utc(2026, 11, 6, 12);
      final off = destinationPoint(start, 0, 200); // 200 m ao norte: fora da rota
      final fix = VehicleLocation(position: off, accuracyMeters: 5, timestamp: t0, speedMps: 10, headingDegrees: 0);
      final pose = PosePredictor().pose(fix: fix, heading: 0, now: t0.add(const Duration(seconds: 10)), route: RouteMatcher(r))!;
      expect(pose.onRoute, isFalse);
      expect(pose.predictedMs, 2500);
      expect(distanceMeters(off, pose.position), closeTo(25, 0.5)); // 10 m/s × 2,5 s, não 10 s
    });

    test('velocidade da ECU manda quando informada', () {
      final t0 = DateTime.utc(2026, 11, 6, 12);
      final fix = VehicleLocation(position: start, accuracyMeters: 5, timestamp: t0, speedMps: 5, headingDegrees: 90);
      final pose = PosePredictor().pose(fix: fix, heading: 90, now: t0.add(const Duration(seconds: 1)), speedMps: 15)!;
      expect(distanceMeters(start, pose.position), closeTo(15, 0.5));
    });
  });

  test('zoom por velocidade', () {
    expect(autoZoomForSpeed(0), 17);
    expect(autoZoomForSpeed(40), closeTo(16.4, 0.01));
    expect(autoZoomForSpeed(200), 14.4);
  });
}
