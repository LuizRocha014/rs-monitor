import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nav_core/io.dart';
import 'package:nav_core/nav_core.dart';
import 'package:obd_core/io.dart';
import 'package:obd_core/obd_core.dart';
import 'package:obd_core/sim.dart';
import 'package:path_provider/path_provider.dart';
import 'package:rs_data/rs_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/map/recent_destinations.dart';
import '../features/navigation/active_route.dart';
import '../features/navigation/pose_feed.dart';
import '../features/navigation/simulated_location.dart';
import '../features/navigation/vehicle_tracker.dart';
import '../features/offline_maps/local_regions.dart';
import '../platform/ble_transport.dart';
import '../platform/bt_classic_transport.dart';
import '../platform/car_controller.dart';
import '../platform/foreground_notice.dart';
import '../platform/geolocator_location_service.dart';
import '../platform/permissions.dart';
import '../platform/valhalla_routing_service.dart';
import 'settings.dart';

/// Tudo que vive enquanto o motor Flutter viver — inclusive sem tela (Android Auto, tela apagada).
class AppServices {
  AppServices._({
    required this.prefs,
    required this.settingsRepository,
    required this.db,
    required this.vehicle,
    required this.client,
    required LocationService location,
    required this.geocoder,
    OfflineRoutingService? routing,
  }) {
    gps = SwitchableLocationService(
      real: location,
      simulated: RouteDriveLocationService(currentRoute: () => activeRoute.state.route),
      useSimulated: settings.simulateGps,
    );
    tracker = VehicleTracker(gps);
    regionStore = LocalRegionStore();
    valhalla = ValhallaRoutingService(store: regionStore, regions: regionStore.list);
    this.routing = routing ?? valhalla;
    recents = RecentDestinations(prefs);
    activeRoute = ActiveRouteController(routing: this.routing, tracker: tracker);
    poseFeed = PoseFeed(tracker: tracker, activeRoute: activeRoute, ecuSpeedMps: _ecuSpeedMps);
    client.readings.listen(buffer.add);
    client.statusStream.listen((s) {
      final info = s.info;
      if (info != null && info != _savedInfo) {
        _savedInfo = info;
        unawaited(db.updateVehicleEcu(vehicle.id, info));
      }
    });
    recorder = Recorder(client, db, vehicle.id);
    diagnostics = DiagnosticsController(client, db, vehicle.id);
    performance = PerformanceController(client, db, vehicle.id);
    connection = ConnectionController(client, ForegroundNotice(client));
    // Por último: o controlador do Android Auto usa tudo acima (OBD, performance, navegação).
    car = CarController(this);
    client.setDashboardSensors(settings.dashboardSensors);
  }

  /// [location], [geocoder] e [routing] trocáveis nos testes.
  static Future<AppServices> create({
    RsDatabase? database,
    LocationService? location,
    GeocodingService? geocoder,
    OfflineRoutingService? routing,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final db = database ?? RsDatabase();
    return AppServices._(
      prefs: prefs,
      settingsRepository: SettingsRepository(prefs),
      db: db,
      vehicle: await db.defaultVehicle(),
      client: ObdClient(),
      location: location ?? GeolocatorLocationService(),
      geocoder: geocoder ?? NominatimGeocoder(),
      routing: routing,
    );
  }

  final SharedPreferences prefs;
  final SettingsRepository settingsRepository;
  final RsDatabase db;
  final Vehicle vehicle;
  final ObdClient client;
  final buffer = TelemetryBuffer();
  late final Recorder recorder;
  late final DiagnosticsController diagnostics;
  late final PerformanceController performance;
  late final ConnectionController connection;
  late final CarController car;

  // ---- Navegação (compartilhada entre o mapa do celular e o do Android Auto) ----
  /// GPS real ou simulado (Conexão → Ferramentas). Quem escuta não percebe a troca.
  late final SwitchableLocationService gps;
  LocationService get location => gps;
  late final VehicleTracker tracker;

  /// Poses a 5 Hz para os mapas (previstas entre as leituras do GPS).
  late final PoseFeed poseFeed;
  late final LocalRegionStore regionStore;
  late final ValhallaRoutingService valhalla;
  late final OfflineRoutingService routing;
  final GeocodingService geocoder;
  late final RecentDestinations recents;
  late final ActiveRouteController activeRoute;
  ElmInfo? _savedInfo;

  /// Configuração atual. Para trocar, use [updateSettings] (o celular e o carro passam por ele).
  late Settings settings = settingsRepository.load();
  final _settingsUpdates = StreamController<Settings>.broadcast();

  Stream<Settings> get settingsUpdates => _settingsUpdates.stream;

  /// Velocidade da ECU para prever a posição, só quando confiável: OBD real conectado, leitura recente, GPS real.
  double? _ecuSpeedMps() {
    if (gps.usingSimulated || settings.adapter == AdapterKind.simulated) return null;
    final snap = client.snapshot;
    if (!snap.status.phase.isConnected) return null;
    final s = snap[Pids.speed.key];
    if (s == null || s.freshness != SensorFreshness.fresh) return null;
    final kmh = snap.value(Pids.speed);
    return kmh == null ? null : kmh / 3.6;
  }

  Future<void> updateSettings(Settings value) async {
    settings = value;
    unawaited(gps.setSimulated(value.simulateGps));
    client.setDashboardSensors(value.dashboardSensors);
    _settingsUpdates.add(value);
    await settingsRepository.save(value);
  }
}

class ConnectionController {
  ConnectionController(this.client, this.notice);

  final ObdClient client;
  final ForegroundNotice notice;

  /// Devolve a mensagem de erro, ou nulo se começou a conectar.
  Future<String?> connect(Settings s) async {
    if (!s.adapterChosen) return 'Escolha o adaptador em Conexão.';
    final denied = await requestAdapterPermissions(s.adapter);
    if (denied != null) return denied;
    await client.start(transportFactory(s));
    try {
      await notice.start();
    } on Exception {
      // Android 12+ pode recusar iniciar o serviço em primeiro plano sem tela do app (só o Android Auto aberto).
      // A leitura segue: o Android Auto mantém o processo vivo; só fica sem a notificação.
    }
    return null;
  }

  Future<void> disconnect() async {
    await client.stop();
    await notice.stop();
  }

  static Transport Function() transportFactory(Settings s) => switch (s.adapter) {
        AdapterKind.simulated => SimulatedTransport.new,
        AdapterKind.bluetooth => () => BtClassicTransport(s.btAddress!, name: s.btName),
        AdapterKind.ble => () => BleTransport(s.bleId!, name: s.bleName),
        AdapterKind.wifi => () => WifiTransport(s.wifiHost, s.wifiPort),
      };
}

// ---------------------------------------------------------------------------
// Gravação de sessão

class RecordingState {
  const RecordingState({this.active = false, this.startedAt, this.samples = 0});

  final bool active;
  final DateTime? startedAt;
  final int samples;
}

class Recorder {
  Recorder(this.client, this.db, this.vehicleId);

  final ObdClient client;
  final RsDatabase db;
  final int vehicleId;

  final _states = StreamController<RecordingState>.broadcast();
  final _pending = <({String pid, int tMs, double value})>[];
  RecordingState _state = const RecordingState();
  StreamSubscription<Reading>? _subscription;
  Timer? _flushTimer;
  int? _sessionId;
  int _startMs = 0;

  RecordingState get state => _state;

  Stream<RecordingState> get states => _states.stream;

  /// Início da gravação no relógio do cliente (para a janela "Sessão" dos gráficos).
  int? get startClockMs => _state.active ? _startMs : null;

  Future<void> start() async {
    if (_state.active) return;
    final startedAt = DateTime.now();
    _sessionId = await db.startSession(vehicleId, startedAt);
    _startMs = client.nowMs;
    _emit(RecordingState(active: true, startedAt: startedAt));
    client.setProfile(this, ReadProfile.dashboard);
    _subscription = client.readings.listen((r) {
      _pending.add((pid: r.def.key, tMs: r.tMs - _startMs, value: r.value));
      _emit(RecordingState(active: true, startedAt: startedAt, samples: _state.samples + 1));
    });
    _flushTimer = Timer.periodic(const Duration(seconds: 1), (_) => _flush());
  }

  Future<void> stop() async {
    if (!_state.active) return;
    await _subscription?.cancel();
    _flushTimer?.cancel();
    await _flush();
    await db.endSession(_sessionId!, DateTime.now());
    client.setProfile(this, null);
    _sessionId = null;
    _emit(const RecordingState());
  }

  Future<void> toggle() => _state.active ? stop() : start();

  /// CSV com uma coluna por sensor; cada linha repete o último valor conhecido dos outros.
  Future<File> exportCsv(DriveSession session) async {
    final samples = await db.samplesOf(session.id);
    final keys = [for (final d in Pids.all) if (samples.any((s) => s.pid == d.key)) d.key];
    final last = <String, double>{};
    final buffer = StringBuffer('t_s,${keys.join(',')}\n');
    for (final s in samples) {
      last[s.pid] = s.value;
      buffer
        ..write((s.tMs / 1000).toStringAsFixed(3))
        ..write(',')
        ..writeln(keys.map((k) => last[k]?.toStringAsFixed(2) ?? '').join(','));
    }
    final dir = await getTemporaryDirectory();
    final stamp = session.startedAt.toIso8601String().substring(0, 19).replaceAll(':', '-');
    final file = File('${dir.path}/rs-monitor-$stamp.csv');
    return file.writeAsString(buffer.toString());
  }

  Future<void> _flush() async {
    final id = _sessionId;
    if (id == null || _pending.isEmpty) return;
    final rows = List.of(_pending);
    _pending.clear();
    await db.insertSamples(id, rows);
  }

  void _emit(RecordingState state) {
    _state = state;
    _states.add(state);
  }
}

// ---------------------------------------------------------------------------
// Diagnóstico

class DiagnosticsState {
  const DiagnosticsState({this.reading = false, this.report, this.error});

  final bool reading;
  final DtcReport? report;
  final String? error;
}

class DiagnosticsController {
  DiagnosticsController(this.client, this.db, this.vehicleId);

  final ObdClient client;
  final RsDatabase db;
  final int vehicleId;
  final _states = StreamController<DiagnosticsState>.broadcast();
  DiagnosticsState _state = const DiagnosticsState();

  DiagnosticsState get state => _state;

  Stream<DiagnosticsState> get states => _states.stream;

  Future<DtcReport?> read() async {
    if (_state.reading) return _state.report;
    _emit(DiagnosticsState(reading: true, report: _state.report));
    try {
      final report = await client.readDtcs();
      await db.insertDtcScan(vehicleId, report);
      _emit(DiagnosticsState(report: report));
      return report;
    } catch (e) {
      _emit(DiagnosticsState(report: _state.report, error: e is StateError ? e.message : '$e'));
      return null;
    }
  }

  void _emit(DiagnosticsState s) {
    _state = s;
    _states.add(s);
  }
}

// ---------------------------------------------------------------------------
// Performance

class PerfView {
  const PerfView({required this.kind, required this.state, this.elapsedMs = 0, this.speed, this.result, this.reason});

  final PerfKind kind;
  final PerfState state;
  final int elapsedMs;
  final double? speed;
  final PerfResult? result;
  final String? reason;
}

class PerformanceController {
  PerformanceController(this.client, this.db, this.vehicleId);

  final ObdClient client;
  final RsDatabase db;
  final int vehicleId;
  final _views = StreamController<PerfView>.broadcast();
  PerfView _view = const PerfView(kind: PerfKind.zeroTo100, state: PerfState.idle);
  StreamSubscription<Reading>? _subscription;
  Timer? _ticker;

  PerfView get view => _view;

  Stream<PerfView> get views => _views.stream;

  void select(PerfKind kind) {
    if (_view.state == PerfState.armed || _view.state == PerfState.running) return;
    _emit(PerfView(kind: kind, state: PerfState.idle));
  }

  void arm() {
    final detector = PerfDetector(_view.kind)..arm();
    client.setProfile(this, ReadProfile.performance);
    _subscription?.cancel();
    _subscription = client.readings.where((r) => r.def == Pids.speed).listen((r) => _onSpeed(detector, r));
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (detector.state == PerfState.running) {
        _emit(PerfView(kind: detector.kind, state: detector.state, elapsedMs: detector.elapsedMs(client.nowMs), speed: _view.speed));
      }
    });
    _emit(PerfView(kind: detector.kind, state: PerfState.armed));
  }

  void cancel() {
    _finish();
    _emit(PerfView(kind: _view.kind, state: PerfState.idle));
  }

  void _onSpeed(PerfDetector detector, Reading r) {
    detector.feed(r.value, r.tMs);
    switch (detector.state) {
      case PerfState.finished:
        final result = detector.result!;
        _finish();
        unawaited(db.insertPerfRun(vehicleId, result));
        _emit(PerfView(kind: detector.kind, state: PerfState.finished, result: result, elapsedMs: result.durationMs));
      case PerfState.invalid:
        _finish();
        _emit(PerfView(kind: detector.kind, state: PerfState.invalid, reason: detector.invalidReason));
      default:
        _emit(PerfView(
          kind: detector.kind,
          state: detector.state,
          speed: r.value,
          elapsedMs: detector.elapsedMs(client.nowMs),
        ));
    }
  }

  void _finish() {
    _subscription?.cancel();
    _subscription = null;
    _ticker?.cancel();
    _ticker = null;
    client.setProfile(this, null);
  }

  void _emit(PerfView v) {
    _view = v;
    _views.add(v);
  }
}

/// Liga o perfil de leitura das telas quando o app está visível.
void setUiProfile(AppServices services, ReadProfile? profile) {
  services.client.setProfile(#ui, profile);
  if (kDebugMode) debugPrint('perfil da tela: ${profile?.name ?? 'nenhum'}');
}
