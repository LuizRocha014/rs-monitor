import 'dart:async';

import 'package:geolocator_android/geolocator_android.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:nav_core/nav_core.dart';

/// GPS do celular pelo geolocator (Android, FusedLocationProvider), a 1 Hz.
///
/// Publica as leituras cruas convertidas em [VehicleLocation]; a filtragem fica com quem consome ([LocationFilter]).
class GeolocatorLocationService implements LocationService {
  GeolocatorLocationService({GeolocatorPlatform? platform, this.weakAccuracyMeters = 25})
      : _geo = platform ?? GeolocatorPlatform.instance;

  final GeolocatorPlatform _geo;

  /// Acima disso o indicador mostra GPS fraco.
  final double weakAccuracyMeters;

  /// Sem leitura por esse tempo, o GPS passa a "indisponível".
  static const silenceLimit = Duration(seconds: 5);

  final _locations = StreamController<VehicleLocation>.broadcast();
  final _states = StreamController<GpsState>.broadcast();
  GpsState _state = GpsState.searching;
  StreamSubscription<Position>? _positions;
  StreamSubscription<ServiceStatus>? _service;
  Timer? _watchdog;
  DateTime? _lastFixAt;
  bool _tracking = false;

  @override
  Stream<VehicleLocation> get locationStream => _locations.stream;

  @override
  Stream<GpsState> get stateStream => _states.stream;

  @override
  GpsState get state => _state;

  void _set(GpsState s) {
    if (s == _state) return;
    _state = s;
    _states.add(s);
  }

  LocationSettings get _settings => AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 1),
      );

  /// Garante permissão. Devolve falso (e o estado já explica por quê) se não der.
  Future<bool> _ensurePermission() async {
    var permission = await _geo.checkPermission();
    if (permission == LocationPermission.denied) permission = await _geo.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      _set(GpsState.permissionDenied);
      return false;
    }
    return true;
  }

  @override
  Future<void> startTracking() async {
    if (_tracking) return;
    _tracking = true;
    _set(GpsState.searching);
    try {
      if (!await _ensurePermission()) {
        _tracking = false;
        return;
      }
    } on PermissionRequestInProgressException {
      _tracking = false;
      return;
    } on Exception {
      // Pedir permissão exige uma Activity; com só o Android Auto aberto não há nenhuma.
      _set(GpsState.permissionDenied);
      _tracking = false;
      return;
    }
    if (!_tracking) return; // parado enquanto o diálogo estava aberto
    _service = _geo.getServiceStatusStream().listen((status) {
      if (status == ServiceStatus.disabled) {
        _stopPositions();
        _set(GpsState.serviceDisabled);
      } else {
        _set(GpsState.searching);
        _listenPositions();
      }
    }, onError: (Object _) {});
    if (!await _geo.isLocationServiceEnabled()) {
      _set(GpsState.serviceDisabled);
    } else {
      _listenPositions();
    }
    _watchdog = Timer.periodic(const Duration(seconds: 1), (_) {
      final last = _lastFixAt;
      if (last == null) return;
      if (DateTime.now().difference(last) > silenceLimit && (_state == GpsState.active || _state == GpsState.weak)) {
        _set(GpsState.unavailable);
      }
    });
  }

  void _listenPositions() {
    if (_positions != null) return;
    _positions = _geo.getPositionStream(locationSettings: _settings).listen(
      _onPosition,
      onError: (Object e) {
        _stopPositions();
        _set(e is LocationServiceDisabledException ? GpsState.serviceDisabled : GpsState.unavailable);
      },
    );
  }

  void _stopPositions() {
    unawaited(_positions?.cancel());
    _positions = null;
  }

  void _onPosition(Position p) {
    _lastFixAt = DateTime.now();
    final loc = toVehicleLocation(p);
    _set(loc.accuracyMeters <= weakAccuracyMeters ? GpsState.active : GpsState.weak);
    _locations.add(loc);
  }

  @override
  Future<VehicleLocation?> getCurrentLocation() async {
    try {
      final p = await _geo.getCurrentPosition(locationSettings: _settings).timeout(const Duration(seconds: 10));
      return toVehicleLocation(p);
    } on Exception {
      return null;
    }
  }

  @override
  Future<void> stopTracking() async {
    _tracking = false;
    _watchdog?.cancel();
    _watchdog = null;
    await _service?.cancel();
    _service = null;
    _stopPositions();
    _lastFixAt = null;
    _set(GpsState.searching);
  }
}

/// Converte a leitura do geolocator. O Android informa 0 (ou negativo) quando não tem velocidade ou rumo.
VehicleLocation toVehicleLocation(Position p) {
  final speed = p.speed.isFinite && p.speed >= 0 ? p.speed : null;
  // Parado, o rumo do GPS é ruído (ou 0 fixo): só vale com algum movimento.
  final heading = p.heading.isFinite && p.heading >= 0 && (speed ?? 0) >= 1 ? p.heading % 360 : null;
  return VehicleLocation(
    position: GeoPoint(latitude: p.latitude, longitude: p.longitude),
    accuracyMeters: p.accuracy,
    timestamp: p.timestamp,
    speedMps: speed,
    headingDegrees: heading,
  );
}
