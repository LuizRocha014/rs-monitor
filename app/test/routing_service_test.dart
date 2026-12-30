import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nav_core/nav_core.dart';
import 'package:rs_monitor/features/offline_maps/local_regions.dart';
import 'package:rs_monitor/platform/bridge.g.dart';
import 'package:rs_monitor/platform/valhalla_routing_service.dart';

/// Ponte falsa: registra o que o Dart manda e responde como o ValhallaBridge.kt responderia.
class _FakeBridge implements RoutingHostApi {
  final opened = <String>[];
  final requests = <String>[];
  RoutingReply Function(String request) onRoute = (_) => RoutingReply(ok: true, json: _routeJson);
  RoutingReply openReply = RoutingReply(ok: true);

  @override
  Future<RoutingReply> open(String configJson) async {
    opened.add(configJson);
    return openReply;
  }

  @override
  Future<RoutingReply> route(String requestJson) async {
    requests.add(requestJson);
    return onRoute(requestJson);
  }

  @override
  Future<void> close() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _routeJson = jsonEncode({
  'trip': {
    'legs': [
      {'shape': encodePolyline(const [GeoPoint(latitude: -22.3246, longitude: -49.0731), GeoPoint(latitude: -22.3497, longitude: -49.0303)])},
    ],
    'summary': {'length': 5.4, 'time': 600},
    'units': 'kilometers',
  },
});

RegionManifest _manifest(String id, {String engine = '3.9.1'}) => RegionManifest.fromJson({
      'format': 1,
      'id': id,
      'name': id,
      'bounds': {'west': -49.30, 'south': -22.54, 'east': -48.82, 'north': -22.08},
      'builtAt': '2026-11-04T17:00:00+00:00',
      'map': {'file': 'map.pmtiles', 'bytes': 1, 'sha256': 'a'},
      'routing': {'file': 'routing.tar', 'bytes': 1, 'sha256': 'b', 'engineVersion': engine},
    });

void main() {
  const centro = GeoPoint(latitude: -22.3246, longitude: -49.0731);
  const unesp = GeoPoint(latitude: -22.3497, longitude: -49.0303);
  const campinas = GeoPoint(latitude: -22.9056, longitude: -47.0608);
  const template = '{"mjolnir": {"tile_dir": "{TILE_DIR}", "tile_extract": "{TILE_EXTRACT}"}}';

  late _FakeBridge bridge;
  late List<LocalRegion> regions;

  ValhallaRoutingService service() => ValhallaRoutingService(
        store: LocalRegionStore(privateRoot: () async => Directory('/files'), inboxRoot: () async => null),
        regions: () async => regions,
        api: bridge,
        configTemplate: () async => template,
        clock: () => DateTime.utc(2026, 11, 4),
      );

  setUp(() {
    bridge = _FakeBridge();
    regions = [
      LocalRegion(
        id: 'bauru',
        mapFile: File('/files/regions/bauru/map.pmtiles'),
        routingFile: File('/files/regions/bauru/routing.tar'),
        manifest: _manifest('bauru'),
      ),
    ];
  });

  test('abre o motor com o tar da região e converte a rota', () async {
    final s = service();
    final route = await s.calculateRoute(origin: centro, destination: unesp, headingDegrees: 90);
    expect(route.distanceMeters, closeTo(5400, 1e-9));
    expect(route.durationSeconds, 600);
    expect(route.engine, 'valhalla 3.9.1 · bauru');

    final config = jsonDecode(bridge.opened.single) as Map<String, dynamic>;
    expect(config['mjolnir']['tile_extract'], endsWith('routing.tar'));
    final request = jsonDecode(bridge.requests.single) as Map<String, dynamic>;
    expect(request['locations'][0]['heading'], 90);

    // Segunda rota na mesma região não reabre o motor.
    await s.recalculateRoute(currentPosition: unesp, destination: centro);
    expect(bridge.opened, hasLength(1));
  });

  test('destino fora da região: noRegion, sem chamar o motor', () async {
    await expectLater(
      service().calculateRoute(origin: centro, destination: campinas),
      throwsA(isA<RoutingException>().having((e) => e.code, 'code', RoutingErrorCode.noRegion)),
    );
    expect(bridge.requests, isEmpty);
    expect(await service().isRegionAvailable(centro), isTrue);
    expect(await service().isRegionAvailable(campinas), isFalse);
  });

  test('pacote de outra versão do Valhalla: corruptData', () async {
    regions = [
      LocalRegion(
        id: 'bauru',
        mapFile: File('/m'),
        routingFile: File('/r'),
        manifest: _manifest('bauru', engine: '3.8.0'),
      ),
    ];
    await expectLater(
      service().calculateRoute(origin: centro, destination: unesp),
      throwsA(isA<RoutingException>().having((e) => e.code, 'code', RoutingErrorCode.corruptData)),
    );
  });

  test('erro do Valhalla (sem caminho) chega classificado', () async {
    bridge.onRoute = (_) => RoutingReply(
          ok: false,
          code: 'VALHALLA',
          message: 'ErrorResponse(code=442, message=No path could be found for input)',
          json: '{"error_code": 442, "error": "No path could be found for input"}',
        );
    await expectLater(
      service().calculateRoute(origin: centro, destination: unesp),
      throwsA(isA<RoutingException>().having((e) => e.code, 'code', RoutingErrorCode.noRoute)),
    );
  });

  test('motor que não abre: engineInit, e tenta abrir de novo na próxima', () async {
    bridge.openReply = RoutingReply(ok: false, code: 'ENGINE_INIT', message: 'UnsatisfiedLinkError');
    final s = service();
    await expectLater(
      s.calculateRoute(origin: centro, destination: unesp),
      throwsA(isA<RoutingException>().having((e) => e.code, 'code', RoutingErrorCode.engineInit)),
    );
    bridge.openReply = RoutingReply(ok: true);
    await s.calculateRoute(origin: centro, destination: unesp);
    expect(bridge.opened, hasLength(2));
  });
}
