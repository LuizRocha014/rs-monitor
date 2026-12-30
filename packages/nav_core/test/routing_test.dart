import 'dart:convert';
import 'dart:io';

import 'package:nav_core/nav_core.dart';
import 'package:test/test.dart';

GeoPoint p(double lat, double lon) => GeoPoint(latitude: lat, longitude: lon);

void main() {
  group('polyline', () {
    test('exemplo da documentação do Google (precisão 5)', () {
      final points = decodePolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@', precision: 5);
      expect(points, [p(38.5, -120.2), p(40.7, -120.95), p(43.252, -126.453)]);
    });

    test('ida e volta em precisão 6 com coordenadas do Brasil', () {
      final route = [p(-22.314712, -49.060611), p(-22.315001, -49.059999), p(-22.9056, -47.0608)];
      expect(decodePolyline(encodePolyline(route)), route);
    });

    test('vazia e truncada', () {
      expect(decodePolyline(''), isEmpty);
      expect(() => decodePolyline('_p~iF~ps|U_'), throwsFormatException);
    });
  });

  group('requisição do Valhalla', () {
    test('carro, sem manobras, com rumo na origem', () {
      final json = jsonDecode(ValhallaJson.routeRequest(p(-22.31, -49.06), p(-22.33, -49.07), headingDegrees: 370.4))
          as Map<String, dynamic>;
      expect(json['costing'], 'auto');
      expect(json['directions_type'], 'none');
      final locations = json['locations'] as List;
      expect(locations.first['heading'], 10);
      expect(locations.first['heading_tolerance'], 45);
      expect((locations.last as Map).containsKey('heading'), isFalse);
    });
  });

  group('resposta do Valhalla', () {
    final now = DateTime.utc(2026, 11, 4);
    String response(List<List<GeoPoint>> legs, {double km = 3.2, double s = 410}) => jsonEncode({
          'trip': {
            'legs': [
              for (final l in legs) {'shape': encodePolyline(l), 'summary': {}},
            ],
            'summary': {'length': km, 'time': s},
            'units': 'kilometers',
            'status': 0,
          },
        });

    test('converte geometria, distância e tempo', () {
      final r = ValhallaJson.parseRoute(response([
        [p(-22.31, -49.06), p(-22.32, -49.065)],
      ]), engine: 'valhalla 3.9.1', now: now);
      expect(r.geometry, [p(-22.31, -49.06), p(-22.32, -49.065)]);
      expect(r.distanceMeters, closeTo(3200, 1e-9));
      expect(r.durationSeconds, 410);
      expect(r.engine, 'valhalla 3.9.1');
      expect(r.calculatedAt, now);
    });

    test('junta trechos sem repetir o ponto de ligação', () {
      final r = ValhallaJson.parseRoute(response([
        [p(-22.31, -49.06), p(-22.32, -49.065)],
        [p(-22.32, -49.065), p(-22.33, -49.07)],
      ]), engine: 'v', now: now);
      expect(r.geometry.length, 3);
    });

    test('erro "sem via perto" vira região indisponível', () {
      expect(
        () => ValhallaJson.parseRoute(
          jsonEncode({'error_code': 171, 'error': 'No suitable edges near location', 'status_code': 400}),
          engine: 'v',
          now: now,
        ),
        throwsA(isA<RoutingException>().having((e) => e.code, 'code', RoutingErrorCode.noRegion)),
      );
    });

    test('erro "sem caminho" vira sem rota', () {
      expect(ValhallaJson.mapErrorCode(442), RoutingErrorCode.noRoute);
      expect(ValhallaJson.mapErrorCode(999), RoutingErrorCode.internal);
    });

    test('lixo vira erro interno, não exceção solta', () {
      expect(() => ValhallaJson.parseRoute('<html>', engine: 'v', now: now),
          throwsA(isA<RoutingException>().having((e) => e.code, 'code', RoutingErrorCode.internal)));
      expect(() => ValhallaJson.parseRoute('{"trip": {}}', engine: 'v', now: now), throwsA(isA<RoutingException>()));
    });

    final fixture = File('test/fixtures/valhalla_route_bauru.json');
    test('resposta real do Valhalla 3.9.1 (Bauru, gerada pelo pyvalhalla)', () {
      final r = ValhallaJson.parseRoute(fixture.readAsStringSync(), engine: 'valhalla', now: now);
      expect(r.geometry.length, greaterThan(10));
      expect(r.distanceMeters, greaterThan(500));
      expect(r.durationSeconds, greaterThan(30));
      // A linha começa e termina perto dos pontos pedidos (centro de Bauru → Unesp).
      expect(distanceMeters(r.origin, p(-22.3246, -49.0731)), lessThan(150));
      expect(distanceMeters(r.destination, p(-22.3497, -49.0303)), lessThan(150));
    }, skip: fixture.existsSync() ? false : 'gere com tools/offline_maps/route_fixture.py');
  });

  group('configuração do motor', () {
    test('aponta para o tar da região e desliga tráfego/admins', () {
      const template = '{"mjolnir": {"tile_dir": "/data/valhalla", "tile_extract": "/x.tar", "traffic_extract": "/t.tar",'
          ' "admin": "/a.sqlite"}, "loki": {"actions": ["route"]}}';
      final config = jsonDecode(ValhallaJson.configFor(template, tileExtractPath: '/files/regions/bauru/routing.tar', tileDir: '/files/vt'))
          as Map<String, dynamic>;
      final mjolnir = config['mjolnir'] as Map<String, dynamic>;
      expect(mjolnir['tile_extract'], '/files/regions/bauru/routing.tar');
      expect(mjolnir['tile_dir'], '/files/vt');
      expect(mjolnir.containsKey('traffic_extract'), isFalse);
      expect(mjolnir['admin'], '');
      expect(config['loki'], {'actions': ['route']});
    });
  });

  group('manifesto da região', () {
    final json = {
      'format': 1,
      'id': 'bauru',
      'name': 'Bauru e arredores',
      'bounds': {'west': -49.30, 'south': -22.54, 'east': -48.82, 'north': -22.08},
      'builtAt': '2026-11-04T17:00:00+00:00',
      'map': {'file': 'map.pmtiles', 'bytes': 3590234, 'sha256': 'aa'},
      'routing': {'file': 'routing.tar', 'bytes': 1000, 'sha256': 'bb', 'engine': 'valhalla', 'engineVersion': '3.9.1'},
    };

    test('lê limites e arquivos', () {
      final m = RegionManifest.fromJson(json);
      expect(m.bounds.contains(p(-22.31, -49.06)), isTrue);
      expect(m.map.bytes, 3590234);
      expect(m.routing.file, 'routing.tar');
    });

    test('compatibilidade pelo maior.menor do Valhalla', () {
      final m = RegionManifest.fromJson(json);
      expect(m.routingCompatibleWith('3.9.4'), isTrue);
      expect(m.routingCompatibleWith('3.10.0'), isFalse);
    });
  });
}
