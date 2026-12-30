// Teste de integração no aparelho: Flutter → Pigeon → ValhallaBridge.kt → Valhalla Mobile → routing.tar local.
//
// Antes: tools\offline_maps\push-region.ps1 -Region bauru. Depois:
//   cd app && flutter test integration_test/routing_test.dart -d <serial>
// Não usa rede: o Valhalla lê só o tar da região.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nav_core/nav_core.dart';
import 'package:rs_monitor/features/offline_maps/local_regions.dart';
import 'package:rs_monitor/platform/valhalla_routing_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const centro = GeoPoint(latitude: -22.3246, longitude: -49.0731);
  const unesp = GeoPoint(latitude: -22.3497, longitude: -49.0303);
  const aeroporto = GeoPoint(latitude: -22.3450, longitude: -49.0539);
  const campinas = GeoPoint(latitude: -22.9056, longitude: -47.0608);

  testWidgets('Valhalla offline calcula e recalcula no aparelho', (tester) async {
    final store = LocalRegionStore();
    final regions = await store.list();
    final bauru = regions.where((r) => r.id == 'bauru').firstOrNull;
    expect(bauru, isNotNull, reason: 'rode push-region.ps1 -Region bauru antes');
    expect(bauru!.routingUsableWith(ValhallaRoutingService.engineVersion), isTrue,
        reason: 'routing.tar + manifest.json do Valhalla ${ValhallaRoutingService.engineVersion}');

    final service = ValhallaRoutingService(store: store, regions: () async => regions);

    final open = Stopwatch()..start();
    await service.initialize();
    open.stop();

    final first = Stopwatch()..start();
    final route = await service.calculateRoute(origin: centro, destination: unesp);
    first.stop();
    // O mesmo par no PC (pyvalhalla 3.9.1) deu 7,71 km.
    expect(route.distanceMeters, closeTo(7710, 400));
    expect(route.geometry.length, greaterThan(20));
    expect(distanceMeters(route.origin, centro), lessThan(150));
    expect(distanceMeters(route.destination, unesp), lessThan(150));

    final again = Stopwatch()..start();
    final recalculated = await service.recalculateRoute(currentPosition: aeroporto, destination: unesp, headingDegrees: 90);
    again.stop();
    expect(recalculated.distanceMeters, greaterThan(500));
    expect(distanceMeters(recalculated.origin, aeroporto), lessThan(200));

    await expectLater(
      service.calculateRoute(origin: centro, destination: campinas),
      throwsA(isA<RoutingException>().having((e) => e.code, 'code', RoutingErrorCode.noRegion)),
    );

    // ignore: avoid_print
    print('VALHALLA abrir=${open.elapsedMilliseconds} ms, rota=${first.elapsedMilliseconds} ms '
        '(${(route.distanceMeters / 1000).toStringAsFixed(2)} km, ${route.geometry.length} pontos), '
        'recálculo=${again.elapsedMilliseconds} ms');
    await service.dispose();
  });

  testWidgets('região SP: rota longa Bauru → São Paulo e memória do processo', (tester) async {
    const se = GeoPoint(latitude: -23.5505, longitude: -46.6333);
    final store = LocalRegionStore();
    final regions = await store.list();
    final sp = regions.where((r) => r.id == 'sp').firstOrNull;
    if (sp == null) {
      markTestSkipped('região sp não instalada');
      return;
    }
    final service = ValhallaRoutingService(store: store, regions: () async => regions);
    final rssBefore = ProcessInfo.currentRss;
    final watch = Stopwatch()..start();
    final route = await service.calculateRoute(origin: centro, destination: se);
    watch.stop();
    expect(route.engine, endsWith('· sp'), reason: 'Bauru não cobre São Paulo: tem de usar a região sp');
    expect(route.distanceMeters / 1000, inInclusiveRange(300, 380));
    final again = Stopwatch()..start();
    await service.recalculateRoute(currentPosition: aeroporto, destination: se);
    again.stop();
    // ignore: avoid_print
    print('VALHALLA_SP rota=${watch.elapsedMilliseconds} ms (${(route.distanceMeters / 1000).toStringAsFixed(1)} km, '
        '${route.geometry.length} pontos), recálculo=${again.elapsedMilliseconds} ms, '
        'RSS antes=${rssBefore ~/ (1024 * 1024)} MB depois=${ProcessInfo.currentRss ~/ (1024 * 1024)} MB '
        'pico=${ProcessInfo.maxRss ~/ (1024 * 1024)} MB');
    await service.dispose();
  });
}
