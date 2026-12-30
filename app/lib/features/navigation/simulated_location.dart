import 'dart:async';
import 'dart:math' as math;

import 'package:nav_core/nav_core.dart';

/// GPS de teste: anda pela rota ativa a ~50 km/h, uma leitura por segundo com ruído de alguns metros, como um GPS de
/// verdade. Serve para ver a fluidez do mapa sem dirigir (celular e Android Auto). Sem rota, fica parado no último
/// ponto (ou no começo da última rota).
class RouteDriveLocationService implements LocationService {
  RouteDriveLocationService({required this.currentRoute, this.speedKmh = 50, math.Random? random})
      : _random = random ?? math.Random(7);

  /// Rota ativa no momento (função: a rota depende do GPS, e o GPS simulado depende da rota).
  final RouteResult? Function() currentRoute;
  final double speedKmh;
  final math.Random _random;

  final _locations = StreamController<VehicleLocation>.broadcast();
  final _states = StreamController<GpsState>.broadcast();
  Timer? _timer;
  RouteResult? _route;
  RouteMatcher? _matcher;
  double _traveled = 0;
  GeoPoint? _position;
  double _heading = 0;
  double _speed = 0;

  @override
  Stream<VehicleLocation> get locationStream => _locations.stream;

  @override
  Stream<GpsState> get stateStream => _states.stream;

  @override
  GpsState get state => _timer == null ? GpsState.searching : GpsState.active;

  @override
  Future<VehicleLocation?> getCurrentLocation() async => _position == null ? null : _fix();

  @override
  Future<void> startTracking() async {
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => _step());
    _states.add(GpsState.active);
    _step();
  }

  @override
  Future<void> stopTracking() async {
    _timer?.cancel();
    _timer = null;
    _states.add(GpsState.searching);
  }

  void _step() {
    final route = currentRoute();
    if (!identical(route, _route)) {
      _route = route;
      _matcher = route == null ? null : RouteMatcher(route);
      // Rota nova: começa de onde o carro estava (a rota sai da posição atual).
      _traveled = 0;
    }
    final m = _matcher;
    if (m != null) {
      // Acelera até a velocidade alvo e para no destino.
      final target = speedKmh / 3.6;
      _speed = math.min(target, _speed + 2.5);
      final start = m.match(m.route.geometry.first);
      _traveled = math.min(m.length, _traveled + _speed);
      if (_traveled >= m.length) _speed = 0;
      final (p, b) = m.advance(start, _traveled);
      _position = p;
      _heading = b;
    } else {
      _speed = 0;
      _position ??= const GeoPoint(latitude: -22.3246, longitude: -49.0731);
    }
    _locations.add(_fix());
  }

  VehicleLocation _fix() {
    // Ruído de GPS: ±3 m na posição e ±4° no rumo.
    final noisy = destinationPoint(_position!, _random.nextDouble() * 360, _random.nextDouble() * 3);
    return VehicleLocation(
      position: noisy,
      accuracyMeters: 4 + _random.nextDouble() * 3,
      timestamp: DateTime.now(),
      speedMps: _speed,
      headingDegrees: _speed >= 1 ? (_heading + (_random.nextDouble() - 0.5) * 8) % 360 : null,
    );
  }
}

/// Encaminha o GPS real ou o simulado, trocando sem desmontar quem escuta (o VehicleTracker assina uma vez só).
class SwitchableLocationService implements LocationService {
  SwitchableLocationService({required this.real, required this.simulated, bool useSimulated = false}) {
    _useSimulated = useSimulated;
    _subscribe();
  }

  final LocationService real;
  final LocationService simulated;
  late bool _useSimulated;
  bool _tracking = false;
  final _locations = StreamController<VehicleLocation>.broadcast();
  final _states = StreamController<GpsState>.broadcast();
  StreamSubscription<VehicleLocation>? _locSub;
  StreamSubscription<GpsState>? _stateSub;

  bool get usingSimulated => _useSimulated;
  LocationService get _active => _useSimulated ? simulated : real;

  void _subscribe() {
    _locSub = _active.locationStream.listen(_locations.add);
    _stateSub = _active.stateStream.listen(_states.add);
  }

  Future<void> setSimulated(bool value) async {
    if (value == _useSimulated) return;
    final wasTracking = _tracking;
    if (wasTracking) await _active.stopTracking();
    await _locSub?.cancel();
    await _stateSub?.cancel();
    _useSimulated = value;
    _subscribe();
    _states.add(_active.state);
    if (wasTracking) await _active.startTracking();
  }

  @override
  Stream<VehicleLocation> get locationStream => _locations.stream;

  @override
  Stream<GpsState> get stateStream => _states.stream;

  @override
  GpsState get state => _active.state;

  @override
  Future<VehicleLocation?> getCurrentLocation() => _active.getCurrentLocation();

  @override
  Future<void> startTracking() {
    _tracking = true;
    return _active.startTracking();
  }

  @override
  Future<void> stopTracking() {
    _tracking = false;
    return _active.stopTracking();
  }
}
