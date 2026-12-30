import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rs_data/rs_data.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  late Directory dir;

  setUp(() async => dir = await Directory.systemTemp.createTemp('rs_data_'));
  tearDown(() async => dir.delete(recursive: true));

  test('banco da versão 1 ganha a tabela de regiões sem perder as sessões', () async {
    final file = File('${dir.path}/rs.db');

    // Monta um banco "v1": o esquema atual sem offline_regions e com user_version = 1.
    var db = RsDatabase(NativeDatabase(file));
    final vehicle = await db.defaultVehicle();
    final session = await db.startSession(vehicle.id, DateTime.utc(2026, 11, 3));
    await db.close();
    final raw = sqlite.sqlite3.open(file.path);
    raw.execute('DROP TABLE offline_regions');
    raw.execute('PRAGMA user_version = 1');
    raw.dispose();

    db = RsDatabase(NativeDatabase(file));
    expect(db.schemaVersion, 2);
    final sessions = await db.watchSessions().first;
    expect(sessions.single.session.id, session, reason: 'dados do OBD continuam');

    await db.upsertOfflineRegion(OfflineRegionsCompanion.insert(
      id: 'bauru',
      name: 'Bauru e arredores',
      south: -22.54,
      west: -49.30,
      north: -22.08,
      east: -48.82,
      mapPackageVersion: 'protomaps-v4@2026-11-04T17:19:42Z',
      routingPackageVersion: 'valhalla-3.9.1@2026-11-04T17:19:42Z',
      mapInstalled: true,
      routingInstalled: true,
      bytes: 21633114,
      downloadedAt: DateTime.utc(2026, 11, 4),
    ));
    await db.markRegionVerified('bauru', DateTime.utc(2026, 11, 4, 1), problem: 'rota corrompida');
    final row = (await db.offlineRegionList()).single;
    expect(row.integrityProblem, 'rota corrompida');
    expect(row.verifiedAt, isNotNull);

    // Atualizar a mesma região não duplica.
    await db.upsertOfflineRegion(OfflineRegionsCompanion(
      id: const Value('bauru'),
      name: const Value('Bauru e arredores'),
      south: const Value(-22.54),
      west: const Value(-49.30),
      north: const Value(-22.08),
      east: const Value(-48.82),
      mapPackageVersion: const Value('protomaps-v4@2026-11-11T00:00:00Z'),
      routingPackageVersion: const Value('valhalla-3.9.1@2026-11-11T00:00:00Z'),
      mapInstalled: const Value(true),
      routingInstalled: const Value(true),
      bytes: const Value(1),
      downloadedAt: Value(DateTime.utc(2026, 11, 11)),
      verifiedAt: const Value(null),
      integrityProblem: const Value(null),
    ));
    final updated = await db.offlineRegionList();
    expect(updated, hasLength(1));
    expect(updated.single.integrityProblem, isNull);

    await db.deleteOfflineRegion('bauru');
    expect(await db.offlineRegionList(), isEmpty);
    await db.close();
  });
}
