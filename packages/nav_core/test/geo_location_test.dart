import 'package:nav_core/nav_core.dart';
import 'package:test/test.dart';

GeoPoint p(double lat, double lon) => GeoPoint(latitude: lat, longitude: lon);

void main() {
  final bauru = p(-22.3147, -49.0606);

  group('distância', () {
    test('1 grau de latitude ≈ 111,195 km', () {
      expect(distanceMeters(p(0, 0.5), p(1, 0.5)), closeTo(111194.9, 0.5));
    });

    test('é simétrica e zero no mesmo ponto', () {
      final campinas = p(-22.9056, -47.0608);
      expect(distanceMeters(bauru, bauru), 0);
      expect(distanceMeters(bauru, campinas), closeTo(distanceMeters(campinas, bauru), 1e-6));
      // Bauru → Campinas em linha reta: ~217 km.
      expect(distanceMeters(bauru, campinas) / 1000, closeTo(217, 3));
    });
  });

  group('rumo', () {
    test('pontos cardeais', () {
      expect(bearingDegrees(bauru, p(bauru.latitude + 0.01, bauru.longitude)), closeTo(0, 0.01));
      expect(bearingDegrees(bauru, p(bauru.latitude, bauru.longitude + 0.01)), closeTo(90, 0.01));
      expect(bearingDegrees(bauru, p(bauru.latitude - 0.01, bauru.longitude)), closeTo(180, 0.01));
      expect(bearingDegrees(bauru, p(bauru.latitude, bauru.longitude - 0.01)), closeTo(270, 0.01));
    });

    test('diferença entre rumos dá a volta em 360', () {
      expect(bearingDelta(350, 10), 20);
      expect(bearingDelta(10, 350), 20);
      expect(bearingDelta(90, 270), 180);
      expect(bearingDelta(45, 45), 0);
    });
  });

  group('projeção no segmento', () {
    final a = bauru;
    final b = p(bauru.latitude, bauru.longitude + 0.01); // ~1 km para leste

    test('ponto 50 m ao norte do meio do segmento', () {
      final mid = p(bauru.latitude, bauru.longitude + 0.005);
      final q = p(mid.latitude + 50 / 111194.93, mid.longitude);
      final proj = projectOnSegment(q, a, b);
      expect(proj.distanceMeters, closeTo(50, 0.1));
      expect(proj.fraction, closeTo(0.5, 0.001));
    });

    test('antes do início cai na ponta', () {
      final q = p(bauru.latitude, bauru.longitude - 0.001);
      final proj = projectOnSegment(q, a, b);
      expect(proj.fraction, 0);
      expect(proj.distanceMeters, closeTo(distanceMeters(q, a), 0.1));
    });

    test('segmento degenerado', () {
      final q = p(bauru.latitude + 0.001, bauru.longitude);
      expect(projectOnSegment(q, a, a).distanceMeters, closeTo(distanceMeters(q, a), 0.1));
    });
  });

  group('retângulo', () {
    const bounds = GeoBounds(south: -22.54, west: -49.30, north: -22.08, east: -48.82);
    test('contém Bauru e não Campinas', () {
      expect(bounds.contains(bauru), isTrue);
      expect(bounds.contains(p(-22.9056, -47.0608)), isFalse);
    });
  });

  group('filtro do GPS', () {
    final t0 = DateTime.utc(2026, 11, 4, 12);
    VehicleLocation fix(GeoPoint pos, {double acc = 5, int s = 0}) =>
        VehicleLocation(position: pos, accuracyMeters: acc, timestamp: t0.add(Duration(seconds: s)));

    test('leitura boa', () {
      final f = LocationFilter();
      expect(f.classify(fix(bauru), now: t0), LocationQuality.good);
    });

    test('precisão ruim é exibível mas não boa', () {
      final f = LocationFilter();
      final q = f.classify(fix(bauru, acc: 40), now: t0);
      expect(q, LocationQuality.poorAccuracy);
      expect(q.showable, isTrue);
    });

    test('inválida: (0,0), NaN e fora do mundo', () {
      final f = LocationFilter();
      expect(f.classify(fix(p(0, 0)), now: t0), LocationQuality.invalid);
      expect(f.classify(fix(p(double.nan, 1)), now: t0), LocationQuality.invalid);
      expect(f.classify(fix(p(91, 1)), now: t0), LocationQuality.invalid);
      expect(f.classify(fix(bauru, acc: double.infinity), now: t0), LocationQuality.invalid);
    });

    test('atrasada', () {
      final f = LocationFilter();
      expect(f.classify(fix(bauru), now: t0.add(const Duration(seconds: 4))), LocationQuality.stale);
    });

    test('repetida ou fora de ordem', () {
      final f = LocationFilter();
      f.classify(fix(bauru, s: 2), now: t0.add(const Duration(seconds: 2)));
      expect(f.classify(fix(bauru, s: 1), now: t0.add(const Duration(seconds: 2))), LocationQuality.stale);
    });

    test('salto de 1 km em 1 s é descartado e não vira referência', () {
      final f = LocationFilter();
      f.classify(fix(bauru), now: t0);
      final far = p(bauru.latitude + 0.009, bauru.longitude); // ~1 km
      expect(f.classify(fix(far, s: 1), now: t0.add(const Duration(seconds: 1))), LocationQuality.jump);
      expect(f.lastShowable!.position, bauru);
      // 30 m/s (108 km/h) é normal.
      final next = p(bauru.latitude + 30 / 111194.93 * 2, bauru.longitude);
      expect(f.classify(fix(next, s: 2), now: t0.add(const Duration(seconds: 2))), LocationQuality.good);
    });

    test('a incerteza das leituras absorve parte do deslocamento', () {
      final f = LocationFilter();
      f.classify(fix(bauru, acc: 60), now: t0);
      // 150 m em 1 s seria 150 m/s, mas com ±60 m em cada ponta sobram 30 m: plausível.
      final q = p(bauru.latitude + 150 / 111194.93, bauru.longitude);
      expect(f.classify(fix(q, acc: 60, s: 1), now: t0.add(const Duration(seconds: 1))), LocationQuality.poorAccuracy);
    });
  });

  test('velocidade em km/h', () {
    final l = VehicleLocation(position: bauru, accuracyMeters: 3, timestamp: DateTime(2026), speedMps: 25);
    expect(l.speedKmh, closeTo(90, 1e-9));
    expect(VehicleLocation(position: bauru, accuracyMeters: 3, timestamp: DateTime(2026)).speedKmh, isNull);
  });
}
