import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:obd_core/obd_core.dart';

part 'database.g.dart';

class Vehicles extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get redlineRpm => integer().withDefault(const Constant(6500))();
  IntColumn get shiftStartRpm => integer().withDefault(const Constant(4000))();
  TextColumn get protocol => text().nullable()();
  TextColumn get supportedPids => text().nullable()();
}

class DriveSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get vehicleId => integer().references(Vehicles, #id)();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  TextColumn get kind => text().withDefault(const Constant('DRIVE'))();
}

@TableIndex(name: 'sample_session_pid_t', columns: {#sessionId, #pid, #tMs})
class Samples extends Table {
  IntColumn get sessionId => integer().references(DriveSessions, #id, onDelete: KeyAction.cascade)();
  TextColumn get pid => text()();

  /// Relativo ao início da sessão.
  IntColumn get tMs => integer()();
  RealColumn get value => real()();
}

class PerfRuns extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get vehicleId => integer().references(Vehicles, #id)();
  TextColumn get kind => text()();
  DateTimeColumn get at => dateTime()();
  IntColumn get durationMs => integer()();
  RealColumn get distanceM => real()();
  IntColumn get precisionMs => integer()();
  TextColumn get source => text().withDefault(const Constant('OBD'))();
}

class DtcScans extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get vehicleId => integer().references(Vehicles, #id)();
  DateTimeColumn get at => dateTime()();
  BoolColumn get milOn => boolean().nullable()();
  IntColumn get count => integer()();
}

class DtcEntries extends Table {
  IntColumn get scanId => integer().references(DtcScans, #id, onDelete: KeyAction.cascade)();
  TextColumn get code => text()();
  TextColumn get status => text()();
}

/// Região offline instalada (seção 8.2 da especificação de navegação).
///
/// Espelha o que está em disco: quem manda é a pasta da região com o `manifest.json`. A tela "Regiões offline"
/// reconcilia os dois ao abrir.
class OfflineRegions extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  RealColumn get south => real()();
  RealColumn get west => real()();
  RealColumn get north => real()();
  RealColumn get east => real()();

  /// Ex.: `protomaps-v4@2026-11-04T17:19:42Z`.
  TextColumn get mapPackageVersion => text()();

  /// Ex.: `valhalla-3.9.1@2026-11-04T17:19:42Z`.
  TextColumn get routingPackageVersion => text()();
  BoolColumn get mapInstalled => boolean()();
  BoolColumn get routingInstalled => boolean()();
  IntColumn get bytes => integer()();
  DateTimeColumn get downloadedAt => dateTime()();
  DateTimeColumn get verifiedAt => dateTime().nullable()();

  /// Nulo quando a última verificação passou (ou ainda não houve).
  TextColumn get integrityProblem => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Sessão gravada com a contagem de amostras, para a lista.
class SessionSummary {
  const SessionSummary(this.session, this.samples);

  final DriveSession session;
  final int samples;

  Duration? get duration => session.endedAt?.difference(session.startedAt);
}

@DriftDatabase(tables: [Vehicles, DriveSessions, Samples, PerfRuns, DtcScans, DtcEntries, OfflineRegions])
class RsDatabase extends _$RsDatabase {
  RsDatabase([QueryExecutor? executor]) : super(executor ?? driftDatabase(name: 'rs_monitor'));

  @override
  /// 1: OBD (sessões, performance, falhas). 2: + regiões offline.
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          if (from < 2) await m.createTable(offlineRegions);
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  /// Hoje há um veículo só; fica criado na primeira abertura.
  Future<Vehicle> defaultVehicle() async {
    final existing = await (select(vehicles)..limit(1)).getSingleOrNull();
    if (existing != null) return existing;
    final id = await into(vehicles).insert(VehiclesCompanion.insert(name: 'Sandero RS · F4R'));
    return (select(vehicles)..where((v) => v.id.equals(id))).getSingle();
  }

  Future<void> updateVehicleLimits(int id, {required int redlineRpm, required int shiftStartRpm}) =>
      (update(vehicles)..where((v) => v.id.equals(id))).write(
        VehiclesCompanion(redlineRpm: Value(redlineRpm), shiftStartRpm: Value(shiftStartRpm)),
      );

  Future<void> updateVehicleEcu(int id, ElmInfo info) {
    final pids = info.supportedPids.toList()..sort();
    return (update(vehicles)..where((v) => v.id.equals(id))).write(
      VehiclesCompanion(
        protocol: Value(info.protocol),
        supportedPids: Value(pids.map(hex2).join(',')),
      ),
    );
  }

  // ---- Sessões gravadas ----

  Future<int> startSession(int vehicleId, DateTime startedAt) =>
      into(driveSessions).insert(DriveSessionsCompanion.insert(vehicleId: vehicleId, startedAt: startedAt));

  Future<void> endSession(int sessionId, DateTime endedAt) =>
      (update(driveSessions)..where((s) => s.id.equals(sessionId))).write(DriveSessionsCompanion(endedAt: Value(endedAt)));

  Future<void> insertSamples(int sessionId, List<({String pid, int tMs, double value})> rows) async {
    if (rows.isEmpty) return;
    await batch((b) {
      b.insertAll(samples, [
        for (final r in rows) SamplesCompanion.insert(sessionId: sessionId, pid: r.pid, tMs: r.tMs, value: r.value),
      ]);
    });
  }

  Stream<List<SessionSummary>> watchSessions() {
    final count = samples.sessionId.count();
    final query = select(driveSessions).join([leftOuterJoin(samples, samples.sessionId.equalsExp(driveSessions.id), useColumns: false)])
      ..addColumns([count])
      ..groupBy([driveSessions.id])
      ..orderBy([OrderingTerm.desc(driveSessions.startedAt)]);
    return query.watch().map((rows) => [
          for (final row in rows) SessionSummary(row.readTable(driveSessions), row.read(count) ?? 0),
        ]);
  }

  Future<List<Sample>> samplesOf(int sessionId) =>
      (select(samples)
            ..where((s) => s.sessionId.equals(sessionId))
            ..orderBy([(s) => OrderingTerm.asc(s.tMs)]))
          .get();

  Future<void> deleteSession(int sessionId) => (delete(driveSessions)..where((s) => s.id.equals(sessionId))).go();

  // ---- Performance ----

  Future<void> insertPerfRun(int vehicleId, PerfResult result) => into(perfRuns).insert(
        PerfRunsCompanion.insert(
          vehicleId: vehicleId,
          kind: result.kind.name,
          at: result.at,
          durationMs: result.durationMs,
          distanceM: result.distanceM,
          precisionMs: result.precisionMs,
        ),
      );

  Stream<List<PerfRun>> watchPerfRuns(PerfKind kind, {int limit = 10}) => (select(perfRuns)
        ..where((r) => r.kind.equals(kind.name))
        ..orderBy([(r) => OrderingTerm.desc(r.at)])
        ..limit(limit))
      .watch();

  // ---- Falhas ----

  Future<void> insertDtcScan(int vehicleId, DtcReport report) => transaction(() async {
        final scanId = await into(dtcScans).insert(
          DtcScansCompanion.insert(vehicleId: vehicleId, at: report.at, milOn: Value(report.milOn), count: report.codes.length),
        );
        await batch((b) {
          b.insertAll(dtcEntries, [
            for (final c in report.codes) DtcEntriesCompanion.insert(scanId: scanId, code: c.code, status: c.status.name),
          ]);
        });
      });

  Stream<List<DtcScan>> watchDtcScans({int limit = 20}) => (select(dtcScans)
        ..orderBy([(s) => OrderingTerm.desc(s.at)])
        ..limit(limit))
      .watch();

  // ---- Regiões offline ----

  Future<void> upsertOfflineRegion(OfflineRegionsCompanion region) =>
      into(offlineRegions).insertOnConflictUpdate(region);

  Future<void> markRegionVerified(String id, DateTime at, {String? problem}) =>
      (update(offlineRegions)..where((r) => r.id.equals(id))).write(
        OfflineRegionsCompanion(verifiedAt: Value(at), integrityProblem: Value(problem)),
      );

  Future<void> deleteOfflineRegion(String id) => (delete(offlineRegions)..where((r) => r.id.equals(id))).go();

  Future<List<OfflineRegion>> offlineRegionList() =>
      (select(offlineRegions)..orderBy([(r) => OrderingTerm.asc(r.name)])).get();

  Stream<List<OfflineRegion>> watchOfflineRegions() =>
      (select(offlineRegions)..orderBy([(r) => OrderingTerm.asc(r.name)])).watch();
}
