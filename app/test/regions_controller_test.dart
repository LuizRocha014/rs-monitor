import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rs_data/rs_data.dart';
import 'package:rs_monitor/features/offline_maps/local_regions.dart';
import 'package:rs_monitor/features/offline_maps/regions_controller.dart';
import 'package:rs_monitor/platform/bridge.g.dart';
import 'package:rs_monitor/platform/valhalla_routing_service.dart';

class _Bridge implements RoutingHostApi {
  int closes = 0;

  @override
  Future<RoutingReply> open(String configJson) async => RoutingReply(ok: true);

  @override
  Future<RoutingReply> route(String requestJson) async => RoutingReply(ok: false, code: 'INTERNAL', message: 'não usado');

  @override
  Future<void> close() async => closes++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory root;
  late HttpServer server;
  late RsDatabase db;
  late RegionsController controller;
  late _Bridge bridge;
  var changes = 0;
  final map = List<int>.generate(64 * 1024, (i) => i & 0xff);
  final routing = List<int>.generate(96 * 1024, (i) => (i * 7) & 0xff);
  late Map<String, List<int>> files;

  Map<String, Object> manifest({String builtAt = '2026-11-04T17:00:00+00:00'}) => {
        'format': 1,
        'id': 'bauru',
        'name': 'Bauru e arredores',
        'bounds': {'west': -49.30, 'south': -22.54, 'east': -48.82, 'north': -22.08},
        'builtAt': builtAt,
        'map': {'file': 'map.pmtiles', 'bytes': map.length, 'sha256': sha256.convert(map).toString()},
        'routing': {
          'file': 'routing.tar',
          'bytes': routing.length,
          'sha256': sha256.convert(routing).toString(),
          'engineVersion': '3.9.1',
        },
      };

  List<int> catalog({String builtAt = '2026-11-04T17:00:00+00:00'}) => utf8.encode(jsonEncode({
        'format': 1,
        'regions': [
          {
            'id': 'bauru',
            'name': 'Bauru e arredores',
            'bounds': {'west': -49.30, 'south': -22.54, 'east': -48.82, 'north': -22.08},
            'builtAt': builtAt,
            'bytes': map.length + routing.length,
            'engineVersion': '3.9.1',
            'manifest': 'bauru/manifest.json',
          },
        ],
      }));

  setUp(() async {
    root = await Directory.systemTemp.createTemp('rs_regions_');
    files = {
      'catalog.json': catalog(),
      'bauru/manifest.json': utf8.encode(jsonEncode(manifest())),
      'bauru/map.pmtiles': map,
      'bauru/routing.tar': routing,
    };
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final port = server.port;
    server.listen((req) async {
      final body = files[req.uri.path.substring(1)];
      if (body == null) {
        req.response.statusCode = 404;
      } else {
        req.response.add(body);
      }
      await req.response.close();
    });
    db = RsDatabase(NativeDatabase.memory());
    bridge = _Bridge();
    changes = 0;
    final store = LocalRegionStore(privateRoot: () async => root, inboxRoot: () async => null);
    controller = RegionsController(
      db: db,
      store: store,
      routing: ValhallaRoutingService(store: store, regions: store.list, api: bridge, configTemplate: () async => '{}'),
      catalogUrl: () => 'http://127.0.0.1:$port/catalog.json',
      onRegionsChanged: () => changes++,
    );
  });

  tearDown(() async {
    await controller.dispose();
    await db.close();
    await server.close(force: true);
    await root.delete(recursive: true);
  });

  RegionItem item() => controller.current!.items.single;

  test('catálogo → baixar → instalada na tabela → verificar → excluir', () async {
    await controller.refresh();
    expect(controller.current!.catalogError, isNull);
    expect(item().status, RegionStatus.notInstalled);
    expect(item().bytes, map.length + routing.length);

    await controller.install('bauru');
    expect(item().status, RegionStatus.installed);
    expect(changes, 1, reason: 'o mapa recarrega');
    final row = (await db.offlineRegionList()).single;
    expect(row.mapInstalled && row.routingInstalled, isTrue);
    expect(row.routingPackageVersion, startsWith('valhalla-3.9.1@'));
    expect(controller.current!.usedBytes, greaterThanOrEqualTo(map.length + routing.length));

    final report = await controller.verify('bauru');
    expect(report.ok, isTrue);
    expect((await db.offlineRegionList()).single.verifiedAt, isNotNull);

    await controller.remove('bauru');
    expect(bridge.closes, greaterThan(0), reason: 'fecha o motor antes de apagar o tar');
    expect(await db.offlineRegionList(), isEmpty);
    expect(item().status, RegionStatus.notInstalled);
  });

  test('catálogo com pacote novo marca atualização disponível', () async {
    await controller.refresh();
    await controller.install('bauru');
    files['catalog.json'] = catalog(builtAt: '2026-11-11T17:00:00+00:00');
    await controller.refresh();
    expect(item().status, RegionStatus.updateAvailable);
  });

  test('arquivo corrompido aparece como corrompida', () async {
    await controller.refresh();
    await controller.install('bauru');
    await File('${root.path}/regions/bauru/routing.tar').writeAsBytes([1, 2, 3]);
    final report = await controller.verify('bauru');
    expect(report.ok, isFalse);
    await controller.refresh(fetchCatalog: false);
    expect(item().status, RegionStatus.corrupt);
  });

  test('região copiada pelo adb entra na tabela; catálogo fora do ar vira mensagem', () async {
    final dir = Directory('${root.path}/regions/bauru')..createSync(recursive: true);
    File('${dir.path}/map.pmtiles').writeAsBytesSync(map);
    File('${dir.path}/routing.tar').writeAsBytesSync(routing);
    File('${dir.path}/manifest.json').writeAsStringSync(jsonEncode(manifest()));
    await server.close(force: true);

    await controller.refresh();
    expect(controller.current!.catalogError, isNotNull);
    expect(item().status, RegionStatus.installed);
    expect((await db.offlineRegionList()).single.id, 'bauru');
  });
}
