import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nav_core/nav_core.dart';
import 'package:rs_monitor/features/navigation/active_route.dart';
import 'package:rs_monitor/features/navigation/vehicle_tracker.dart';

class _FakeLocation implements LocationService {
  final _loc = StreamController<VehicleLocation>.broadcast();
  final _states = StreamController<GpsState>.broadcast();
  int starts = 0;
  int stops = 0;

  void emit(VehicleLocation l) => _loc.add(l);

  @override
  Stream<VehicleLocation> get locationStream => _loc.stream;

  @override
  Stream<GpsState> get stateStream => _states.stream;

  @override
  GpsState get state => GpsState.searching;

  @override
  Future<VehicleLocation?> getCurrentLocation() async => null;

  @override
  Future<void> startTracking() async => starts++;

  @override
  Future<void> stopTracking() async => stops++;
}

/// Motor falso: cada chamada fica pendente até o teste completar.
class _FakeRouting implements OfflineRoutingService {
  final calls = <(GeoPoint, Completer<RouteResult>)>[];

  @override
  Future<RouteResult> calculateRoute({required GeoPoint origin, required GeoPoint destination, double? headingDegrees}) {
    final c = Completer<RouteResult>();
    calls.add((destination, c));
    return c.future;
  }

  @override
  Future<RouteResult> recalculateRoute({required GeoPoint currentPosition, required GeoPoint destination, double? headingDegrees}) =>
      calculateRoute(origin: currentPosition, destination: destination);

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> isRegionAvailable(GeoPoint position) async => true;
}

RouteResult _route(GeoPoint to) => RouteResult(
      geometry: [const GeoPoint(latitude: -22.32, longitude: -49.07), to],
      distanceMeters: 1000,
      durationSeconds: 120,
      engine: 'teste',
      calculatedAt: DateTime.utc(2026, 11, 6),
    );

void main() {
  const here = GeoPoint(latitude: -22.3246, longitude: -49.0731);
  const unesp = GeoPoint(latitude: -22.3497, longitude: -49.0303);
  const centro = GeoPoint(latitude: -22.3147, longitude: -49.0606);

  test('GPS compartilhado: liga na primeira tela e só desliga quando a última solta', () async {
    final gps = _FakeLocation();
    final tracker = VehicleTracker(gps);
    await tracker.acquire(); // mapa do celular
    await tracker.acquire(); // mapa do carro
    expect(gps.starts, 1);
    await tracker.release();
    expect(gps.stops, 0, reason: 'o carro ainda usa');
    await tracker.release();
    expect(gps.stops, 1);
    await tracker.release(); // a mais: não desequilibra
    expect(gps.stops, 1);
  });

  test('leitura inválida não vira posição; rumo parado fica o último', () async {
    final gps = _FakeLocation();
    final tracker = VehicleTracker(gps);
    final states = <TrackerState>[];
    tracker.changes.listen(states.add);
    gps.emit(VehicleLocation(position: here, accuracyMeters: 5, timestamp: DateTime.now(), speedMps: 10, headingDegrees: 80));
    gps.emit(VehicleLocation(position: const GeoPoint(latitude: 0, longitude: 0), accuracyMeters: 5, timestamp: DateTime.now()));
    gps.emit(VehicleLocation(position: here, accuracyMeters: 5, timestamp: DateTime.now().add(const Duration(seconds: 1))));
    await pumpEventQueue();
    expect(states, hasLength(2), reason: '(0,0) descartado');
    expect(tracker.state.heading, 80, reason: 'parado mantém o rumo');
  });

  test('rota ativa: sem GPS explica; com GPS calcula; a última escolha vence', () async {
    final gps = _FakeLocation();
    final tracker = VehicleTracker(gps);
    final routing = _FakeRouting();
    final active = ActiveRouteController(routing: routing, tracker: tracker);

    await active.planTo(unesp, label: 'Unesp');
    expect(active.state.error?.message, contains('Sem posição do GPS'));
    expect(active.state.destination, unesp);

    gps.emit(VehicleLocation(position: here, accuracyMeters: 5, timestamp: DateTime.now()));
    await pumpEventQueue();
    final first = active.planTo(unesp, label: 'Unesp');
    expect(active.state.routing, isTrue);
    final second = active.planTo(centro, label: 'Centro'); // mudou de ideia antes da primeira terminar
    routing.calls[1].$2.complete(_route(centro));
    routing.calls[0].$2.complete(_route(unesp)); // chega depois: descartada
    await Future.wait([first, second]);
    expect(active.state.label, 'Centro');
    expect(active.state.route?.destination, centro);

    final version = active.state.version;
    active.clear();
    expect(active.state.hasDestination, isFalse);
    expect(active.state.version, greaterThan(version));
  });
}
