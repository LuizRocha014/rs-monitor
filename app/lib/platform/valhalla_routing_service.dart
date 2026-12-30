import 'dart:async';

import 'package:flutter/services.dart';
import 'package:nav_core/nav_core.dart';

import '../features/offline_maps/local_regions.dart';
import 'bridge.g.dart';

/// [OfflineRoutingService] com o Valhalla Mobile pela ponte Pigeon (`ValhallaBridge.kt`).
///
/// Um motor aberto por vez, com o `routing.tar` da região que cobre a rota. Rotas que cruzam a borda entre duas
/// regiões não são suportadas nesta versão (plano, decisão 3).
class ValhallaRoutingService implements OfflineRoutingService {
  ValhallaRoutingService({
    required this.store,
    required this.regions,
    RoutingHostApi? api,
    Future<String> Function()? configTemplate,
    DateTime Function()? clock,
  })  : _api = api ?? RoutingHostApi(),
        _template = configTemplate ?? (() => rootBundle.loadString('assets/valhalla/config.json')),
        _clock = clock ?? DateTime.now;

  /// Versão do Valhalla dentro do `valhalla-mobile` 0.6.4 (o pacote de rota precisa bater).
  static const engineVersion = '3.9.1';

  final LocalRegionStore store;

  /// Regiões instaladas (o provider já importa a caixa de entrada).
  final Future<List<LocalRegion>> Function() regions;
  final RoutingHostApi _api;
  final Future<String> Function() _template;
  final DateTime Function() _clock;

  String? _openRegionId;

  /// Serializa abrir/rotear: o motor é um só e a ponte não pode receber um `open` no meio de uma rota.
  Future<void> _queue = Future.value();

  Future<T> _serial<T>(Future<T> Function() task) {
    final result = _queue.then((_) => task());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  @override
  Future<void> initialize() async {
    final usable = (await regions()).where((r) => r.routingUsableWith(engineVersion));
    if (usable.isEmpty) return; // sem região de rota: o erro aparece quando pedirem uma rota
    await _serial(() => _open(usable.first));
  }

  @override
  Future<bool> isRegionAvailable(GeoPoint position) async =>
      (await regions()).any((r) => r.routingUsableWith(engineVersion) && r.covers(position));

  @override
  Future<RouteResult> calculateRoute({required GeoPoint origin, required GeoPoint destination, double? headingDegrees}) =>
      _route(origin, destination, headingDegrees);

  @override
  Future<RouteResult> recalculateRoute({
    required GeoPoint currentPosition,
    required GeoPoint destination,
    double? headingDegrees,
  }) =>
      _route(currentPosition, destination, headingDegrees);

  Future<RouteResult> _route(GeoPoint origin, GeoPoint destination, double? heading) async {
    final installed = await regions();
    final covering = installed
        .where((r) => r.routingUsableWith(engineVersion) && r.covers(origin) && r.covers(destination))
        .toList()
      ..sort((a, b) => a.area.compareTo(b.area));
    // A já aberta, se servir (trocar de tar custa a abertura); senão a menor que cobre os dois pontos.
    final region = covering.where((r) => r.id == _openRegionId).firstOrNull ?? covering.firstOrNull;
    if (region == null) {
      final withRouting = installed.where((r) => r.routingFile != null);
      final usable = withRouting.where((r) => r.routingUsableWith(engineVersion));
      if (withRouting.isNotEmpty && usable.isEmpty) {
        throw const RoutingException(
          RoutingErrorCode.corruptData,
          'Pacote de rota sem manifesto ou gerado por outra versão do Valhalla (o app usa $engineVersion)',
        );
      }
      throw RoutingException(
        RoutingErrorCode.noRegion,
        usable.isEmpty
            ? 'Nenhuma região com rota offline instalada'
            : 'Origem e destino precisam estar dentro da mesma região offline instalada',
      );
    }
    return _serial(() async {
      if (_openRegionId != region.id) await _open(region);
      final RoutingReply reply;
      try {
        reply = await _api.route(ValhallaJson.routeRequest(origin, destination, headingDegrees: heading));
      } on PlatformException catch (e) {
        throw RoutingException(RoutingErrorCode.internal, 'Ponte Flutter/Kotlin: ${e.message ?? e.code}');
      }
      if (!reply.ok) throw _replyError(reply);
      return ValhallaJson.parseRoute(reply.json ?? '', engine: 'valhalla $engineVersion · ${region.id}', now: _clock());
    });
  }

  Future<void> _open(LocalRegion region) async {
    _openRegionId = null;
    final config = ValhallaJson.configFor(
      await _template(),
      tileExtractPath: region.routingFile!.path,
      tileDir: (await store.valhallaWorkDir()).path,
    );
    final RoutingReply reply;
    try {
      reply = await _api.open(config);
    } on PlatformException catch (e) {
      throw RoutingException(RoutingErrorCode.internal, 'Ponte Flutter/Kotlin: ${e.message ?? e.code}');
    }
    if (!reply.ok) throw _replyError(reply);
    _openRegionId = region.id;
  }

  RoutingException _replyError(RoutingReply reply) {
    final message = reply.message ?? 'erro sem descrição';
    return switch (reply.code) {
      'VALHALLA' => _valhallaError(reply.json) ?? RoutingException(RoutingErrorCode.internal, message),
      'ENGINE_INIT' => RoutingException(RoutingErrorCode.engineInit, message),
      'CORRUPT_DATA' => RoutingException(RoutingErrorCode.corruptData, message),
      _ => RoutingException(RoutingErrorCode.internal, message),
    };
  }

  RoutingException? _valhallaError(String? json) {
    if (json == null) return null;
    try {
      ValhallaJson.parseRoute(json, engine: '', now: _clock());
      return null;
    } on RoutingException catch (e) {
      return e;
    }
  }

  /// Fecha o motor (antes de trocar ou apagar o tar da região aberta). A próxima rota reabre.
  Future<void> release() => _serial(() async {
        _openRegionId = null;
        try {
          await _api.close();
        } on PlatformException {
          // Motor já fechado ou ponte indisponível: nada a liberar.
        }
      });

  Future<void> dispose() async {
    _openRegionId = null;
    try {
      await _api.close();
    } on Object {
      // App fechando: nada a fazer.
    }
  }
}
