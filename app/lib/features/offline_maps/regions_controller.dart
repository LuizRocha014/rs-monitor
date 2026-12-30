import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:nav_core/io.dart';
import 'package:nav_core/nav_core.dart';
import 'package:rs_data/rs_data.dart';

import '../../platform/valhalla_routing_service.dart';
import 'local_regions.dart';

enum RegionStatus { notInstalled, downloading, installed, updateAvailable, incompatible, corrupt, failed }

/// Uma linha da tela "Regiões offline": o que o catálogo oferece somado ao que está no aparelho.
class RegionItem {
  const RegionItem({
    required this.id,
    required this.name,
    required this.status,
    this.remote,
    this.local,
    this.row,
    this.task,
  });

  final String id;
  final String name;
  final RegionStatus status;
  final RegionCatalogEntry? remote;
  final LocalRegion? local;
  final OfflineRegion? row;
  final RegionTask? task;

  int get bytes => row?.bytes ?? remote?.bytes ?? 0;
  bool get installed => local != null;
  DateTime? get installedBuiltAt => local?.manifest?.builtAt;
}

class RegionsView {
  const RegionsView({
    required this.catalogUrl,
    required this.items,
    required this.usedBytes,
    this.loadingCatalog = false,
    this.catalogError,
    this.verifying = const {},
  });

  final String catalogUrl;
  final List<RegionItem> items;
  final int usedBytes;
  final bool loadingCatalog;
  final String? catalogError;

  /// Regiões com verificação de integridade em andamento.
  final Set<String> verifying;
}

/// Junta o [RegionInstaller] (disco + rede), a tabela `OfflineRegions` e o motor de rotas.
///
/// O disco manda: a cada atualização a tabela é reconciliada com as pastas instaladas.
class RegionsController {
  RegionsController({
    required this.db,
    required this.store,
    required this.routing,
    required this.catalogUrl,
    required this.onRegionsChanged,
    this.installerFactory,
    this.hasher,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final RsDatabase db;
  final LocalRegionStore store;
  final ValhallaRoutingService routing;

  /// Lida a cada atualização (a pessoa pode trocar na tela).
  final String Function() catalogUrl;

  /// Avisado quando uma região entra, sai ou muda: o mapa recarrega.
  final void Function() onRegionsChanged;
  /// Para testes: troca o instalador (ex.: outro servidor).
  final RegionInstaller Function(Directory regionsDir)? installerFactory;

  /// sha256 dos arquivos; no app, o nativo (`FileHashHostApi`). Nulo = Dart puro (testes).
  final Future<String> Function(String path)? hasher;
  final DateTime Function() _clock;

  final _view = StreamController<RegionsView>.broadcast();
  RegionsView? _last;
  RegionCatalog? _catalog;
  String? _catalogError;
  bool _loadingCatalog = false;
  final _verifying = <String>{};
  RegionInstaller? _installer;
  StreamSubscription<RegionTask>? _taskSub;
  DateTime _lastProgressPush = DateTime.fromMillisecondsSinceEpoch(0);

  Stream<RegionsView> get view => _view.stream;
  RegionsView? get current => _last;

  Future<RegionInstaller> _ensureInstaller() async {
    final existing = _installer;
    if (existing != null) return existing;
    final dir = await store.regionsDir();
    final installer = installerFactory?.call(dir) ??
        RegionInstaller(
          regionsDir: dir,
          engineVersion: ValhallaRoutingService.engineVersion,
          // O Valhalla lê o tar aberto: fecha antes de trocar ou apagar a pasta.
          beforeSwap: (_) => routing.release(),
          hasher: hasher,
        );
    await installer.cleanup();
    _taskSub = installer.updates.listen((task) {
      // Progresso a no máximo 4 por segundo; mudança de fase passa sempre.
      final now = _clock();
      if (task.phase == RegionTaskPhase.downloading && now.difference(_lastProgressPush).inMilliseconds < 250) return;
      _lastProgressPush = now;
      unawaited(_publish());
    });
    return _installer = installer;
  }

  /// Relê o disco e, se [fetchCatalog], o catálogo remoto.
  Future<void> refresh({bool fetchCatalog = true}) async {
    final installer = await _ensureInstaller();
    if (fetchCatalog) {
      _loadingCatalog = true;
      await _publish();
      try {
        _catalog = await installer.fetchCatalog(Uri.parse(catalogUrl()));
        _catalogError = null;
      } on RegionInstallException catch (e) {
        _catalogError = e.message;
      } on FormatException catch (e) {
        _catalogError = 'URL inválida: ${e.message}';
      } finally {
        _loadingCatalog = false;
      }
    }
    await _reconcile();
    await _publish();
  }

  Future<void> install(String id) async {
    final entry = _catalog?.entries.where((e) => e.id == id).firstOrNull;
    if (entry == null) return;
    final installer = await _ensureInstaller();
    try {
      final manifest = await installer.install(entry);
      await db.upsertOfflineRegion(_rowFor(manifest, downloadedAt: _clock()));
      onRegionsChanged();
    } on RegionInstallException {
      // O erro fica na tarefa (installer.tasks) e aparece na linha da região.
    }
    await refresh(fetchCatalog: false);
  }

  void cancel(String id) => _installer?.cancel(id);

  Future<RegionIntegrity> verify(String id) async {
    final installer = await _ensureInstaller();
    _verifying.add(id);
    await _publish();
    try {
      final report = await installer.verify(id);
      await db.markRegionVerified(id, _clock(), problem: report.problem);
      return report;
    } finally {
      _verifying.remove(id);
      await _publish();
    }
  }

  Future<void> remove(String id) async {
    final installer = await _ensureInstaller();
    await installer.remove(id);
    await db.deleteOfflineRegion(id);
    onRegionsChanged();
    await refresh(fetchCatalog: false);
  }

  /// Regiões em disco sem linha na tabela (ex.: copiadas pelo adb) entram; linhas sem pasta saem.
  Future<void> _reconcile() async {
    final local = await store.list();
    final rows = {for (final r in await db.offlineRegionList()) r.id: r};
    for (final region in local) {
      final manifest = region.manifest;
      if (manifest == null) continue;
      final row = rows[region.id];
      final expected = _rowFor(manifest, downloadedAt: row?.downloadedAt ?? await region.mapFile.lastModified());
      if (row == null || row.routingPackageVersion != expected.routingPackageVersion.value ||
          row.mapPackageVersion != expected.mapPackageVersion.value) {
        await db.upsertOfflineRegion(expected);
      }
    }
    final localIds = local.map((r) => r.id).toSet();
    for (final id in rows.keys.where((id) => !localIds.contains(id))) {
      await db.deleteOfflineRegion(id);
    }
  }

  OfflineRegionsCompanion _rowFor(RegionManifest m, {required DateTime downloadedAt}) => OfflineRegionsCompanion(
        id: Value(m.id),
        name: Value(m.name),
        south: Value(m.bounds.south),
        west: Value(m.bounds.west),
        north: Value(m.bounds.north),
        east: Value(m.bounds.east),
        mapPackageVersion: Value('protomaps-v4@${m.builtAt.toUtc().toIso8601String()}'),
        routingPackageVersion: Value('valhalla-${m.routingEngineVersion}@${m.builtAt.toUtc().toIso8601String()}'),
        mapInstalled: const Value(true),
        routingInstalled: const Value(true),
        bytes: Value(m.map.bytes + m.routing.bytes),
        downloadedAt: Value(downloadedAt),
        // Pacote novo: a verificação anterior não vale mais.
        verifiedAt: const Value(null),
        integrityProblem: const Value(null),
      );

  /// Nunca lança: é chamado a cada progresso, e uma corrida com a troca de pastas não pode derrubar o download.
  Future<void> _publish() async {
    try {
      await _publishUnsafe();
    } on FileSystemException {
      // Pastas mudando durante a instalação: a próxima atualização mostra o estado certo.
    }
  }

  Future<void> _publishUnsafe() async {
    if (_view.isClosed) return;
    final installer = _installer;
    final local = await store.list();
    final rows = {for (final r in await db.offlineRegionList()) r.id: r};
    final remote = {for (final e in _catalog?.entries ?? const <RegionCatalogEntry>[]) e.id: e};
    final ids = {...remote.keys, ...local.map((r) => r.id)};
    final items = [
      for (final id in ids)
        _item(id, remote[id], local.where((r) => r.id == id).firstOrNull, rows[id], installer?.tasks[id]),
    ]..sort((a, b) => a.name.compareTo(b.name));
    final view = RegionsView(
      catalogUrl: catalogUrl(),
      items: items,
      usedBytes: await installer?.usedBytes() ?? 0,
      loadingCatalog: _loadingCatalog,
      catalogError: _catalogError,
      verifying: Set.unmodifiable(_verifying),
    );
    _last = view;
    _view.add(view);
  }

  RegionItem _item(String id, RegionCatalogEntry? remote, LocalRegion? local, OfflineRegion? row, RegionTask? task) {
    const engine = ValhallaRoutingService.engineVersion;
    final RegionStatus status;
    if (task != null && task.active) {
      status = RegionStatus.downloading;
    } else if (local != null) {
      final manifest = local.manifest;
      if (row?.integrityProblem != null) {
        status = RegionStatus.corrupt;
      } else if (!local.routingUsableWith(engine)) {
        status = RegionStatus.incompatible;
      } else if (remote != null && manifest != null && remote.builtAt.isAfter(manifest.builtAt)) {
        status = RegionStatus.updateAvailable;
      } else {
        status = RegionStatus.installed;
      }
    } else if (task?.phase == RegionTaskPhase.failed) {
      status = RegionStatus.failed;
    } else if (remote != null && remote.engineVersion.split('.').take(2).join('.') != engine.split('.').take(2).join('.')) {
      status = RegionStatus.incompatible;
    } else {
      status = RegionStatus.notInstalled;
    }
    return RegionItem(
      id: id,
      name: remote?.name ?? local?.manifest?.name ?? row?.name ?? id,
      status: status,
      remote: remote,
      local: local,
      row: row,
      task: task,
    );
  }

  Future<void> dispose() async {
    await _taskSub?.cancel();
    await _installer?.dispose();
    await _view.close();
  }
}
