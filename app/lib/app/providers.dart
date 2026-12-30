import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nav_core/nav_core.dart';
import 'package:obd_core/obd_core.dart';
import 'package:rs_data/rs_data.dart';

import '../features/map/recent_destinations.dart';
import '../features/offline_maps/local_regions.dart';
import '../features/navigation/active_route.dart';
import '../features/navigation/vehicle_tracker.dart';
import '../features/offline_maps/regions_controller.dart';
import '../platform/bridge.g.dart';
import '../platform/valhalla_routing_service.dart';
import 'services.dart';
import 'settings.dart';

/// Substituído no `main` pela instância criada antes do `runApp`.
final servicesProvider = Provider<AppServices>((ref) => throw UnimplementedError('servicesProvider sem override'));

Stream<T> _currentThen<T>(T current, Stream<T> next) async* {
  yield current;
  yield* next;
}

final snapshotProvider = StreamProvider<VehicleSnapshot>((ref) {
  final client = ref.watch(servicesProvider).client;
  return _currentThen(client.snapshot, client.snapshots);
});

final recordingProvider = StreamProvider<RecordingState>((ref) {
  final recorder = ref.watch(servicesProvider).recorder;
  return _currentThen(recorder.state, recorder.states);
});

final diagnosticsProvider = StreamProvider<DiagnosticsState>((ref) {
  final d = ref.watch(servicesProvider).diagnostics;
  return _currentThen(d.state, d.states);
});

final perfProvider = StreamProvider<PerfView>((ref) {
  final p = ref.watch(servicesProvider).performance;
  return _currentThen(p.view, p.views);
});

final sessionsProvider = StreamProvider<List<SessionSummary>>((ref) => ref.watch(servicesProvider).db.watchSessions());

final dtcScansProvider = StreamProvider<List<DtcScan>>((ref) => ref.watch(servicesProvider).db.watchDtcScans());

final perfRunsProvider = StreamProvider.family<List<PerfRun>, PerfKind>(
  (ref, kind) => ref.watch(servicesProvider).db.watchPerfRuns(kind),
);

final rawLogProvider = StreamProvider<List<String>>((ref) async* {
  final client = ref.watch(servicesProvider).client;
  yield client.rawLog;
  await for (final _ in client.rawStream) {
    yield client.rawLog;
  }
});

class SettingsNotifier extends Notifier<Settings> {
  @override
  Settings build() {
    final services = ref.watch(servicesProvider);
    // O Android Auto também troca configurações (ex.: "usar o simulador").
    final subscription = services.settingsUpdates.listen((s) => state = s);
    ref.onDispose(subscription.cancel);
    return services.settings;
  }

  Future<void> save(Settings value) => ref.read(servicesProvider).updateSettings(value);
}

final settingsProvider = NotifierProvider<SettingsNotifier, Settings>(SettingsNotifier.new);

extension SnapshotRef on WidgetRef {
  VehicleSnapshot snapshot() => watch(snapshotProvider).value ?? read(servicesProvider).client.snapshot;
}

// Os serviços de navegação moram no AppServices (o Android Auto usa os mesmos); os providers só os expõem.

/// GPS do celular (cru). As telas usam o [vehicleTrackerProvider], que filtra e liga/desliga por uso.
final locationServiceProvider = Provider<LocationService>((ref) => ref.watch(servicesProvider).location);

final vehicleTrackerProvider = Provider<VehicleTracker>((ref) => ref.watch(servicesProvider).tracker);

/// Destino e rota ativos (mesmos no celular e no carro).
final activeRouteProvider = Provider<ActiveRouteController>((ref) => ref.watch(servicesProvider).activeRoute);

final localRegionStoreProvider = Provider<LocalRegionStore>((ref) => ref.watch(servicesProvider).regionStore);

/// Regiões com mapa instalado. `ref.invalidate` para procurar de novo (ex.: depois de copiar uma pelo adb).
final localRegionsProvider = FutureProvider<List<LocalRegion>>((ref) => ref.watch(localRegionStoreProvider).list());

/// Motor de rotas offline (Valhalla). Abre sob demanda, na primeira rota.
final routingServiceProvider = Provider<OfflineRoutingService>((ref) => ref.watch(servicesProvider).routing);

final valhallaServiceProvider = Provider<ValhallaRoutingService>((ref) => ref.watch(servicesProvider).valhalla);

/// Tela "Regiões offline": catálogo, downloads, verificação e remoção.
final regionsControllerProvider = Provider<RegionsController>((ref) {
  final services = ref.watch(servicesProvider);
  final controller = RegionsController(
    db: services.db,
    store: ref.watch(localRegionStoreProvider),
    routing: ref.watch(valhallaServiceProvider),
    catalogUrl: () => services.settings.regionCatalogUrl,
    onRegionsChanged: () => ref.invalidate(localRegionsProvider),
    hasher: FileHashHostApi().sha256,
  );
  ref.onDispose(controller.dispose);
  return controller;
});

final regionsViewProvider = StreamProvider<RegionsView>((ref) async* {
  final controller = ref.watch(regionsControllerProvider);
  final current = controller.current;
  if (current != null) yield current;
  yield* controller.view;
});

/// Busca de endereços (Nominatim: só ao confirmar, 1 req/s, com cache). Precisa de internet.
final geocodingServiceProvider = Provider<GeocodingService>((ref) => ref.watch(servicesProvider).geocoder);

/// Destinos escolhidos pela busca, guardados no aparelho (funcionam offline).
final recentDestinationsProvider = Provider<RecentDestinations>((ref) => ref.watch(servicesProvider).recents);
