import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nav_core/nav_core.dart';
import 'package:rs_monitor/features/navigation/active_route.dart';
import 'package:rs_monitor/features/navigation/pose_feed.dart';
import 'package:rs_monitor/features/navigation/simulated_location.dart';
import 'package:rs_monitor/features/navigation/vehicle_tracker.dart';

class _Quiet implements LocationService {
  final _l = StreamController<VehicleLocation>.broadcast();
  final _s = StreamController<GpsState>.broadcast();
  bool tracking = false;

  void emit(VehicleLocation v) => _l.add(v);

  @override
  Stream<VehicleLocation> get locationStream => _l.stream;

  @override
  Stream<GpsState> get stateStream => _s.stream;

  @override
  GpsState get state => GpsState.searching;

  @override
  Future<VehicleLocation?> getCurrentLocation() async => null;

  @override
  Future<void> startTracking() async => tracking = true;

  @override
  Future<void> stopTracking() async => tracking = false;
}

class _NoRouting implements OfflineRoutingService {
  @override
  Future<RouteResult> calculateRoute({required GeoPoint origin, required GeoPoint destination, double? headingDegrees}) =>
      throw UnimplementedError();

  @override
  Future<RouteResult> recalculateRoute({required GeoPoint currentPosition, required GeoPoint destination, double? headingDegrees}) =>
      throw UnimplementedError();

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> isRegionAvailable(GeoPoint position) async => true;
}

void main() {
  const start = GeoPoint(latitude: -22.3246, longitude: -49.0731);
  final end = destinationPoint(start, 90, 2000);
  final route = RouteResult(
    geometry: [start, end],
    distanceMeters: 2000,
    durationSeconds: 150,
    engine: 't',
    calculatedAt: DateTime.utc(2026),
  );

  test('GPS simulado anda pela rota, uma leitura por segundo, com ruído de poucos metros', () async {
    final sim = RouteDriveLocationService(currentRoute: () => route, speedKmh: 72);
    final got = <VehicleLocation>[];
    sim.locationStream.listen(got.add);
    await sim.startTracking();
    await Future<void>.delayed(const Duration(milliseconds: 3100));
    await sim.stopTracking();
    expect(got.length, greaterThanOrEqualTo(3));
    // Acelera 2,5 m/s a cada segundo: anda, e cada vez mais.
    final d1 = distanceMeters(start, got[1].position);
    final d3 = distanceMeters(start, got.last.position);
    expect(d3, greaterThan(d1));
    expect(got.last.headingDegrees, closeTo(90, 6));
  });

  test('trocar real ↔ simulado não desmonta quem escuta', () async {
    final real = _Quiet();
    final sim = _Quiet();
    final sw = SwitchableLocationService(real: real, simulated: sim);
    final got = <VehicleLocation>[];
    sw.locationStream.listen(got.add);
    await sw.startTracking();
    real.emit(VehicleLocation(position: start, accuracyMeters: 3, timestamp: DateTime.now()));
    await sw.setSimulated(true);
    expect(real.tracking, isFalse);
    expect(sim.tracking, isTrue);
    sim.emit(VehicleLocation(position: end, accuracyMeters: 3, timestamp: DateTime.now()));
    real.emit(VehicleLocation(position: start, accuracyMeters: 3, timestamp: DateTime.now())); // ignorado
    await pumpEventQueue();
    expect(got.map((l) => l.position), [start, end]);
  });

  test('entre leituras do GPS saem poses previstas a 5 Hz, coladas na rota', () async {
    final gps = _Quiet();
    final tracker = VehicleTracker(gps);
    final active = ActiveRouteController(routing: _NoRouting(), tracker: tracker);
    final feed = PoseFeed(tracker: tracker, activeRoute: active);
    final poses = <VehiclePose>[];
    feed.poses.listen(poses.add);
    await feed.acquire();
    expect(gps.tracking, isTrue);
    gps.emit(VehicleLocation(position: start, accuracyMeters: 4, timestamp: DateTime.now(), speedMps: 20, headingDegrees: 90));
    await Future<void>.delayed(const Duration(milliseconds: 650));
    await feed.release();
    expect(gps.tracking, isFalse);
    expect(poses.length, greaterThanOrEqualTo(3), reason: 'leitura + tiques de 200 ms');
    // A última pose andou ~0,6 s × 20 m/s pelo rumo.
    expect(distanceMeters(start, poses.last.position), inInclusiveRange(8, 16));
    expect(poses.last.predictedMs, greaterThan(400));
  });
}
