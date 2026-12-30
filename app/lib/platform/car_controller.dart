import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nav_core/nav_core.dart';
import 'package:obd_core/obd_core.dart';
import 'package:rs_data/rs_data.dart';

import '../app/services.dart';
import '../app/settings.dart';
import '../features/map/map_style.dart';
import '../features/navigation/nav_format.dart';
import '../features/offline_maps/local_regions.dart';
import '../ui/fmt.dart';
import 'bridge.g.dart';

/// Lado Dart do Android Auto: publica o estado a 10 Hz enquanto o carro mostra o app
/// (Painel, Telemetria, Falhas, Performance, Conexão) e executa as ações dos botões.
class CarController implements CarFlutterApi {
  CarController(this.services) {
    CarFlutterApi.setUp(this);
    _watchRuns(services.performance.view.kind);
    services.performance.views.listen((v) => _watchRuns(v.kind));
  }

  final AppServices services;
  final _host = CarHostApi();
  Timer? _timer;
  PerfKind? _runsKind;
  StreamSubscription<List<PerfRun>>? _runsSubscription;
  List<PerfRun> _runs = const [];

  ObdClient get _client => services.client;

  @override
  void onCarScreenVisible(bool visible) {
    _client.setProfile(this, visible ? ReadProfile.telemetry : null);
    _timer?.cancel();
    _timer = null;
    if (!visible) return;
    // 10 Hz: o Painel desenhado no carro anima entre as leituras; mais que a ECU entrega não adianta.
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) => _publish());
    _publish();
    final settings = services.settings;
    if (!_client.isRunning && settings.autoConnect && settings.adapterChosen) {
      unawaited(services.connection.connect(settings));
    }
  }

  @override
  void onAction(CarAction action) {
    final perf = services.performance;
    switch (action) {
      case CarAction.startRecording:
        unawaited(services.recorder.start());
      case CarAction.stopRecording:
        unawaited(services.recorder.stop());
      case CarAction.refresh:
        break;
      case CarAction.readDtcs:
        unawaited(_readDtcs());
      case CarAction.armPerformance:
        perf.arm();
      case CarAction.cancelPerformance:
        perf.cancel();
      case CarAction.nextPerformanceKind:
        perf.select(PerfKind.values[(perf.view.kind.index + 1) % PerfKind.values.length]);
      case CarAction.connectSimulator:
        unawaited(_connect(services.settings.copyWith(adapter: AdapterKind.simulated)));
      case CarAction.connectAdapter:
        final s = services.settings;
        final kind = s.btAddress != null
            ? AdapterKind.bluetooth
            : s.bleId != null
            ? AdapterKind.ble
            : AdapterKind.wifi;
        unawaited(_connect(s.copyWith(adapter: kind)));
      case CarAction.disconnect:
        unawaited(services.connection.disconnect());
    }
    _publish();
  }

  Future<void> _connect(Settings settings) async {
    await services.updateSettings(settings);
    String? error;
    try {
      error = await services.connection.connect(settings);
    } on Object catch (e) {
      // Nada pode escapar daqui: uma exceção solta derrubava a conexão sem aviso na central.
      error = '$e';
    }
    if (error != null && kDebugMode) debugPrint('Android Auto: $error');
  }

  void _watchRuns(PerfKind kind) {
    if (kind == _runsKind) return;
    _runsKind = kind;
    _runsSubscription?.cancel();
    _runsSubscription = services.db.watchPerfRuns(kind, limit: 6).listen((runs) => _runs = runs);
  }

  Future<void> _readDtcs() async {
    final report = await services.diagnostics.read();
    final items = report == null
        ? [DtcItem(code: 'Erro', description: services.diagnostics.state.error ?? 'Não foi possível ler', status: '')]
        : [
            for (final c in report.codes)
              DtcItem(code: c.code, description: c.description, status: dtcStatusLabel(c.status)),
          ];
    await _safe(() => _host.publishDtcs(items));
    _publish();
  }

  void _publish() {
    final snap = _client.snapshot;
    final settings = services.settings;
    final report = services.diagnostics.state.report;
    final info = snap.status.info;
    String value(PidDef def) {
      final v = snap.value(def);
      return v == null ? '—' : '${fmtValue(def, v)} ${def.unit}';
    }

    final dtcText = services.diagnostics.state.reading
        ? 'Lendo…'
        : report == null
        ? 'Não lidas'
        : (report.codes.isEmpty
              ? 'Sem falhas'
              : '${report.codes.length} ${report.codes.length == 1 ? 'código' : 'códigos'}');

    unawaited(
      _safe(
        () => _host.publishSnapshot(
          CarSnapshot(
            connected: snap.status.phase.isConnected,
            status: snap.status.phase.isConnected ? 'conectado' : (snap.status.message ?? 'desconectado'),
            speed: snap.value(Pids.speed)?.round().toString() ?? '--',
            rpm: value(Pids.rpm),
            coolant: value(Pids.coolant),
            map: value(Pids.map),
            dtcs: dtcText,
            recording: services.recorder.state.active,
            rpmValue: snap.value(Pids.rpm) ?? 0,
            speedValue: snap.value(Pids.speed) ?? 0,
            redline: settings.redline,
            hz: fmtNum(snap.totalHz, 1),
            values: {
              for (final s in snap.sensors.values)
                if (s.hasValue) s.def.key: s.value!,
            },
            stale: [
              for (final s in snap.sensors.values)
                if (s.freshness == SensorFreshness.stale) s.def.key,
            ],
            shiftSpan: settings.shiftSpan,
            accent: settings.accent.toARGB32(),
            cards: [
              for (final d in settings.dashboardDefs.take(6))
                CarCard(
                  key: d.key,
                  label: d.label.toUpperCase(),
                  unit: d.unit,
                  decimals: d.decimals,
                  min: d.min,
                  max: d.max,
                ),
            ],
            rates: [
              for (final def in {Pids.rpm, Pids.speed, Pids.map, Pids.throttle, ...settings.dashboardDefs})
                ?_rate(snap[def.key]),
            ],
            perf: _perf(snap),
            running: _client.isRunning,
            adapter: info?.adapter ?? settings.adapterDescription,
            protocol: info?.protocol ?? '—',
            supported: info == null ? '—' : '${info.supportedOf(Pids.obd)} de ${Pids.obd.length}',
          ),
        ),
      ),
    );
  }

  CarRate? _rate(SensorStatus? s) {
    if (s == null) return null;
    final unsupported = s.freshness == SensorFreshness.unsupported;
    return CarRate(
      label: s.def.label,
      target: s.targetHz > 0 ? fmtNum(s.targetHz, 1) : '—',
      real: unsupported ? 'n/s' : fmtNum(s.realHz, 1),
      late: !unsupported && s.targetHz > 0 && s.realHz < s.targetHz * .7,
    );
  }

  CarPerf _perf(VehicleSnapshot snap) {
    final view = services.performance.view;
    final last = _runs.isEmpty ? null : _runs.first;
    final ms = switch (view.state) {
      PerfState.running => view.elapsedMs,
      PerfState.finished => view.result!.durationMs,
      _ => last?.durationMs,
    };
    final speedHz = snap[Pids.speed.key]?.realHz ?? 0;
    final precision = view.result?.precisionMs ?? last?.precisionMs;
    final detail = switch (view.state) {
      PerfState.armed =>
        view.kind == PerfKind.sixtyTo120
            ? 'Armado: começa ao passar de 60 km/h. Use só em local fechado.'
            : 'Armado: começa ao sair de 0 km/h. Use só em local fechado.',
      PerfState.invalid => 'Medição descartada: ${view.reason}',
      _ =>
        precision == null
            ? 'Velocidade lida a ${fmtNum(speedHz, 1)} Hz'
            : 'Precisão aprox. ±${fmtSeconds(precision)} s · velocidade a ${fmtNum(speedHz, 1)} Hz',
    };
    return CarPerf(
      kind: view.kind.title,
      state: view.state.name,
      time: ms == null ? '--' : fmtSeconds(ms),
      detail: detail,
      speed: view.speed == null ? '' : '${view.speed!.round()} km/h',
      runDates: [for (final r in _runs) fmtDate(r.at)],
      runMs: [for (final r in _runs) r.durationMs],
    );
  }

  Future<void> _safe(Future<void> Function() call) async {
    try {
      await call();
    } catch (e) {
      if (kDebugMode) debugPrint('Android Auto: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Mapa, rota e busca na central. Mesmo GPS (VehicleTracker) e mesma rota (ActiveRouteController) do celular.

  bool _mapVisible = false;
  Timer? _navTimer;
  StreamSubscription<Object?>? _routeSub;
  int _sentRouteVersion = -1;
  String? _sentStyleRegion;
  int _navTicks = 0;

  @override
  void onMapVisible(bool visible) {
    if (visible == _mapVisible) return;
    _mapVisible = visible;
    _navTimer?.cancel();
    _navTimer = null;
    unawaited(_routeSub?.cancel());
    _routeSub = null;
    if (!visible) {
      unawaited(services.poseFeed.release());
      return;
    }
    // Poses a 5 Hz (GPS previsto entre leituras e colado na rota): o "puck" nativo no carro anima entre elas.
    unawaited(services.poseFeed.acquire());
    // Mapa novo do lado Kotlin: manda estilo e rota de novo.
    _sentRouteVersion = -1;
    _sentStyleRegion = null;
    _routeSub = services.activeRoute.changes.listen((_) => _publishNav());
    // 5 Hz, no ritmo das poses: o lado Kotlin anima a 30 fps entre uma e outra.
    _navTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      // A cada ~10 s confere se a região do mapa ainda é a certa (o carro pode ter saído de Bauru para SP).
      if (_navTicks++ % 50 == 0) unawaited(_publishStyle());
      _publishNav();
    });
    unawaited(_publishStyle().then((_) => _publishNav()));
  }

  Future<void> _publishStyle() async {
    final List<LocalRegion> regions;
    try {
      regions = await services.regionStore.list();
    } on Object catch (e) {
      if (kDebugMode) debugPrint('Android Auto: regiões: $e');
      return;
    }
    final region = regionForMap(regions, services.tracker.state.last?.position);
    if (region == null || region.id == _sentStyleRegion) return;
    _sentStyleRegion = region.id;
    await _safe(
      () => _host.publishMapStyle(
        CarMapStyle(
          regionId: region.id,
          regionLabel: region.label,
          styleJson: buildMapStyle(
            pmtilesPath: region.mapFile.path,
            accent: services.settings.accent,
            includeVehicle: false,
          ),
        ),
      ),
    );
  }

  void _publishNav() {
    if (!_mapVisible) return;
    final t = services.tracker.state;
    final r = services.activeRoute.state;
    final loc = t.last;
    final pose = services.poseFeed.last;
    final routeChanged = r.version != _sentRouteVersion;
    final route = r.route;
    final nav = CarNavState(
      gpsOk: t.gps == GpsState.active || t.gps == GpsState.weak,
      gpsText: gpsLabel(t.gps, loc, simulated: services.gps.usingSimulated),
      lat: pose?.position.latitude ?? loc?.position.latitude,
      lon: pose?.position.longitude ?? loc?.position.longitude,
      heading: pose?.bearing ?? t.heading,
      weak: t.weak,
      speedKmh: pose == null ? loc?.speedKmh : pose.speedMps * 3.6,
      routeVersion: r.version,
      // A linha só vai quando muda: uma rota de 300 km tem milhares de pontos.
      routePolyline6: routeChanged ? (route == null ? '' : encodePolyline(route.geometry)) : null,
      destLat: r.destination?.latitude,
      destLon: r.destination?.longitude,
      destLabel: r.label,
      distanceText: route == null ? null : formatDistance(route.distanceMeters),
      durationText: route == null ? null : formatDuration(route.durationSeconds),
      routing: r.routing,
      routeError: r.error == null ? null : routingErrorText(r.error!),
      hasRegion: _sentStyleRegion != null,
    );
    if (routeChanged) _sentRouteVersion = r.version;
    unawaited(_safe(() => _host.publishNav(nav)));
  }

  @override
  void onSearch(String query) => unawaited(_search(query));

  Future<void> _search(String query) async {
    final q = query.trim();
    final near = services.tracker.state.last?.position;
    CarPlace place(GeocodingResult r) {
      final d = near == null ? null : distanceMeters(near, r.position);
      return CarPlace(
        title: r.title,
        subtitle: [if (d != null) formatDistance(d), if (r.subtitle.isNotEmpty) r.subtitle].join(' · '),
        lat: r.position.latitude,
        lon: r.position.longitude,
        source: r.source,
      );
    }

    if (q.isEmpty) {
      await _safe(() => _host.publishPlaces('', [for (final r in services.recents.load()) place(r)], null));
      return;
    }
    final coords = parseCoordinates(q);
    if (coords != null) {
      final r = GeocodingResult(
        title: 'Coordenada',
        subtitle: '${coords.latitude.toStringAsFixed(5)}, ${coords.longitude.toStringAsFixed(5)}',
        position: coords,
        source: 'coords',
      );
      await _safe(() => _host.publishPlaces(q, [place(r)], null));
      return;
    }
    try {
      final results = await services.geocoder.search(q, near: near);
      await _safe(() => _host.publishPlaces(q, [for (final r in results) place(r)], null));
    } on GeocodingException catch (e) {
      final message = switch (e.code) {
        GeocodingError.offline => 'Sem internet: a busca de endereço precisa de conexão. Use um destino recente.',
        GeocodingError.service => e.message,
      };
      await _safe(() => _host.publishPlaces(q, const [], message));
    }
  }

  @override
  void onPlaceChosen(CarPlace place) {
    final result = GeocodingResult(
      title: place.title,
      // O subtítulo da central traz a distância na frente; nos recentes guarda só o lugar.
      subtitle: place.subtitle.split(' · ').where((p) => !RegExp(r'^[\d.,]+ (m|km)$').hasMatch(p)).join(' · '),
      position: GeoPoint(latitude: place.lat, longitude: place.lon),
      source: place.source,
    );
    if (place.source != 'coords') unawaited(services.recents.add(result));
    unawaited(services.activeRoute.planTo(result.position, label: place.title));
  }

  @override
  void onClearRoute() => services.activeRoute.clear();
}
