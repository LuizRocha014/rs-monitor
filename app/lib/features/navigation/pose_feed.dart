import 'dart:async';

import 'package:nav_core/nav_core.dart';

import 'active_route.dart';
import 'vehicle_tracker.dart';

/// Poses do veículo a 5 Hz para os mapas (celular e Android Auto).
///
/// O GPS entrega 1 leitura por segundo. Entre elas a pose avança pela velocidade — ao longo da rota quando a leitura
/// cai nela, senão pelo rumo suavizado — e o MapLibre anima entre poses próximas (200 ms), sem os saltos de 1 s.
class PoseFeed {
  PoseFeed({
    required this.tracker,
    required this.activeRoute,
    this.ecuSpeedMps,
    this.interval = const Duration(milliseconds: 200),
    PosePredictor? predictor,
    DateTime Function()? clock,
  })  : _predictor = predictor ?? PosePredictor(),
        _clock = clock ?? DateTime.now;

  final VehicleTracker tracker;
  final ActiveRouteController activeRoute;

  /// Velocidade da ECU em m/s quando confiável (OBD real conectado e leitura recente); nula = usa a do GPS.
  /// Responde antes do GPS em arrancada e frenagem.
  final double? Function()? ecuSpeedMps;
  final Duration interval;
  final PosePredictor _predictor;
  final DateTime Function() _clock;

  final _heading = HeadingSmoother();
  final _poses = StreamController<VehiclePose>.broadcast();
  StreamSubscription<TrackerState>? _trackerSub;
  Timer? _timer;
  int _users = 0;
  VehicleLocation? _lastFix;
  RouteResult? _matchedRoute;
  RouteMatcher? _matcher;
  VehiclePose? _last;

  Stream<VehiclePose> get poses => _poses.stream;
  VehiclePose? get last => _last;

  /// Liga o GPS e a geração de poses (cada mapa aberto chama uma vez).
  Future<void> acquire() async {
    if (_users++ == 0) {
      _trackerSub = tracker.changes.listen(_onTracker);
      _onTracker(tracker.state);
      _timer = Timer.periodic(interval, (_) => _tick());
    }
    await tracker.acquire();
  }

  Future<void> release() async {
    if (_users == 0) return;
    if (--_users == 0) {
      _timer?.cancel();
      _timer = null;
      // Sem esperar: o GPS desliga na hora, não depois do cancelamento da assinatura.
      unawaited(_trackerSub?.cancel());
      _trackerSub = null;
    }
    await tracker.release();
  }

  void _onTracker(TrackerState s) {
    final fix = s.last;
    if (fix == null || identical(fix, _lastFix)) return;
    _lastFix = fix;
    _heading.update(fix.headingDegrees, fix.speedMps);
    _tick(); // leitura nova: pose na hora, sem esperar o próximo tique
  }

  void _tick() {
    final route = activeRoute.state.route;
    if (!identical(route, _matchedRoute)) {
      _matchedRoute = route;
      _matcher = route == null ? null : RouteMatcher(route);
    }
    final pose = _predictor.pose(
      fix: _lastFix,
      heading: _heading.value ?? tracker.state.heading,
      now: _clock(),
      speedMps: ecuSpeedMps?.call(),
      route: _matcher,
    );
    if (pose == null) return;
    _last = pose;
    if (!_poses.isClosed) _poses.add(pose);
  }

  Future<void> dispose() async {
    _timer?.cancel();
    await _trackerSub?.cancel();
    await _poses.close();
  }
}
