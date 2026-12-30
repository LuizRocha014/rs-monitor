import 'dart:async';

import 'package:nav_core/nav_core.dart';

import 'vehicle_tracker.dart';

/// Destino e rota ativos — os mesmos no mapa do celular e no do Android Auto.
class ActiveRouteState {
  const ActiveRouteState({this.destination, this.label, this.route, this.routing = false, this.error, this.version = 0});

  final GeoPoint? destination;

  /// Nome do destino quando veio da busca; nulo para toque no mapa.
  final String? label;
  final RouteResult? route;
  final bool routing;
  final RoutingException? error;

  /// Sobe a cada mudança: quem desenha compara para saber se precisa redesenhar.
  final int version;

  bool get hasDestination => destination != null;
}

/// Calcula a rota offline até um destino a partir da posição do [VehicleTracker].
///
/// Etapa 4 (acompanhamento, desvio e recálculo automático) cresce a partir daqui.
class ActiveRouteController {
  ActiveRouteController({required this.routing, required this.tracker});

  final OfflineRoutingService routing;
  final VehicleTracker tracker;

  final _changes = StreamController<ActiveRouteState>.broadcast();
  ActiveRouteState _state = const ActiveRouteState();

  ActiveRouteState get state => _state;
  Stream<ActiveRouteState> get changes => _changes.stream;

  void _set(ActiveRouteState s) {
    _state = s;
    if (!_changes.isClosed) _changes.add(s);
  }

  /// Rota da última posição do GPS até [destination]. Sem GPS, fica o destino com o erro explicado.
  Future<void> planTo(GeoPoint destination, {String? label}) async {
    final origin = tracker.state.last;
    final version = _state.version + 1;
    _set(ActiveRouteState(
      destination: destination,
      label: label,
      routing: origin != null,
      error: origin == null
          ? const RoutingException(RoutingErrorCode.internal, 'Sem posição do GPS para usar como origem')
          : null,
      version: version,
    ));
    if (origin == null) return;
    try {
      final route = await routing.calculateRoute(
        origin: origin.position,
        destination: destination,
        headingDegrees: origin.headingDegrees,
      );
      if (_state.version != version) return; // outro destino foi escolhido no meio
      _set(ActiveRouteState(destination: destination, label: label, route: route, version: version + 1));
    } on RoutingException catch (e) {
      if (_state.version != version) return;
      _set(ActiveRouteState(destination: destination, label: label, error: e, version: version + 1));
    }
  }

  void clear() => _set(ActiveRouteState(version: _state.version + 1));

  Future<void> dispose() => _changes.close();
}
