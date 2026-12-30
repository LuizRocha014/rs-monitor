import 'dart:async';

import 'package:nav_core/nav_core.dart';

/// Posição do veículo já filtrada, para o mapa do celular e o do Android Auto.
class TrackerState {
  const TrackerState({this.last, this.quality, this.gps = GpsState.searching, this.heading = 0});

  /// Última leitura exibível (boa ou imprecisa); nula até o primeiro fix.
  final VehicleLocation? last;
  final LocationQuality? quality;
  final GpsState gps;

  /// Último rumo conhecido: parado, a seta não volta para o norte.
  final double heading;

  bool get weak => quality == LocationQuality.poorAccuracy;
}

/// GPS compartilhado entre as telas: liga quando a primeira tela pede ([acquire]) e desliga quando a última solta
/// ([release]). Aplica o [LocationFilter] uma vez só, para todo mundo.
class VehicleTracker {
  VehicleTracker(this.location, {LocationFilter? filter, DateTime Function()? clock})
      : _filter = filter ?? LocationFilter(),
        _clock = clock ?? DateTime.now {
    _locSub = location.locationStream.listen(_onLocation);
    _stateSub = location.stateStream.listen((gps) => _emit(_state = _copy(gps: gps)));
    _state = TrackerState(gps: location.state);
  }

  final LocationService location;
  final LocationFilter _filter;
  final DateTime Function() _clock;
  late final StreamSubscription<VehicleLocation> _locSub;
  late final StreamSubscription<GpsState> _stateSub;
  final _changes = StreamController<TrackerState>.broadcast();
  late TrackerState _state;
  int _users = 0;

  TrackerState get state => _state;
  Stream<TrackerState> get changes => _changes.stream;

  /// Quantas telas estão usando o GPS agora.
  int get users => _users;

  Future<void> acquire() async {
    if (_users++ == 0) await location.startTracking();
  }

  Future<void> release() async {
    if (_users == 0) return;
    if (--_users == 0) await location.stopTracking();
  }

  /// Religa o GPS (o geolocator para as leituras quando a Activity do celular sai e não volta sozinho).
  Future<void> restart() async {
    if (_users == 0) return;
    await location.stopTracking();
    await location.startTracking();
  }

  void _onLocation(VehicleLocation loc) {
    final quality = _filter.classify(loc, now: _clock());
    if (!quality.showable) return;
    _state = TrackerState(last: loc, quality: quality, gps: _state.gps, heading: loc.headingDegrees ?? _state.heading);
    _emit(_state);
  }

  TrackerState _copy({GpsState? gps}) =>
      TrackerState(last: _state.last, quality: _state.quality, gps: gps ?? _state.gps, heading: _state.heading);

  void _emit(TrackerState s) {
    if (!_changes.isClosed) _changes.add(s);
  }

  Future<void> dispose() async {
    await _locSub.cancel();
    await _stateSub.cancel();
    unawaited(_changes.close());
  }
}
