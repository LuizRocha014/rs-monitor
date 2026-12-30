import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:nav_core/io.dart';
import 'package:nav_core/nav_core.dart';
import 'package:test/test.dart';

/// Servidor HTTP de verdade em 127.0.0.1, com Range e falhas sob encomenda.
class _Server {
  _Server._(this._server, this.files);

  static Future<_Server> start(Map<String, List<int>> files) async =>
      _Server._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0), files).._listen();

  final HttpServer _server;
  final Map<String, List<int>> files;
  final requests = <({String path, String? range})>[];

  /// Corta a conexão de [dropPath] depois de N bytes, uma vez (simula queda do Wi-Fi).
  int? dropAfterBytes;
  String? dropPath;

  /// Atraso por bloco de 4 KB (para dar tempo de cancelar).
  Duration chunkDelay = Duration.zero;

  Uri url(String path) => Uri.parse('http://127.0.0.1:${_server.port}/$path');

  void _listen() {
    _server.listen((req) async {
      final path = req.uri.path.substring(1);
      final range = req.headers.value(HttpHeaders.rangeHeader);
      requests.add((path: path, range: range));
      final body = files[path];
      if (body == null) {
        req.response.statusCode = 404;
        await req.response.close();
        return;
      }
      var start = 0;
      if (range != null) {
        start = int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!);
        req.response
          ..statusCode = HttpStatus.partialContent
          ..headers.set(HttpHeaders.contentRangeHeader, 'bytes $start-${body.length - 1}/${body.length}');
      }
      req.response.contentLength = body.length - start;
      final drop = path == dropPath ? dropAfterBytes : null;
      if (drop != null) dropAfterBytes = null;
      try {
        for (var i = start; i < body.length; i += 4096) {
          final end = (i + 4096).clamp(0, body.length);
          if (drop != null && i - start >= drop) {
            // Encerra antes do Content-Length anunciado: o Dart derruba a conexão e o cliente vê a resposta curta.
            await req.response.close().catchError((Object _) {});
            return;
          }
          req.response.add(body.sublist(i, end));
          if (chunkDelay > Duration.zero) await Future<void>.delayed(chunkDelay);
          await req.response.flush();
        }
        await req.response.close();
      } on Object {
        // cliente cancelou
      }
    });
  }

  Future<void> close() => _server.close(force: true);
}

List<int> _bytes(int n, int seed) => Uint8List.fromList(List.generate(n, (i) => (i * 31 + seed) & 0xff));
String _sha(List<int> b) => sha256.convert(b).toString();

Map<String, dynamic> _manifest(String id, List<int> map, List<int> routing, {String engine = '3.9.1', String builtAt = '2026-11-04T17:00:00+00:00'}) => {
      'format': 1,
      'id': id,
      'name': 'Região $id',
      'bounds': {'west': -49.30, 'south': -22.54, 'east': -48.82, 'north': -22.08},
      'builtAt': builtAt,
      'map': {'file': 'map.pmtiles', 'bytes': map.length, 'sha256': _sha(map)},
      'routing': {'file': 'routing.tar', 'bytes': routing.length, 'sha256': _sha(routing), 'engineVersion': engine},
    };

void main() {
  late Directory root;
  late _Server server;
  late RegionInstaller installer;
  final map = _bytes(300 * 1024, 1);
  final routing = _bytes(500 * 1024, 2);
  final swaps = <String>[];

  RegionCatalogEntry entry({String engine = '3.9.1'}) => RegionCatalogEntry(
        id: 'bauru',
        name: 'Bauru',
        bounds: const GeoBounds(south: -22.54, west: -49.30, north: -22.08, east: -48.82),
        builtAt: DateTime.utc(2026, 11, 4),
        bytes: map.length + routing.length,
        engineVersion: engine,
        manifestUrl: server.url('bauru/manifest.json'),
      );

  setUp(() async {
    root = await Directory.systemTemp.createTemp('regions_');
    server = await _Server.start({
      'bauru/manifest.json': utf8.encode(jsonEncode(_manifest('bauru', map, routing))),
      'bauru/map.pmtiles': map,
      'bauru/routing.tar': routing,
      'catalog.json': utf8.encode(jsonEncode({
        'format': 1,
        'generatedAt': '2026-11-04T18:00:00+00:00',
        'regions': [
          {
            'id': 'bauru',
            'name': 'Bauru e arredores',
            'bounds': {'west': -49.30, 'south': -22.54, 'east': -48.82, 'north': -22.08},
            'builtAt': '2026-11-04T17:00:00+00:00',
            'bytes': map.length + routing.length,
            'engineVersion': '3.9.1',
            'manifest': 'bauru/manifest.json',
          },
        ],
      })),
    });
    swaps.clear();
    installer = RegionInstaller(
      regionsDir: Directory('${root.path}/regions'),
      engineVersion: '3.9.1',
      beforeSwap: (id) async => swaps.add(id),
    );
  });

  tearDown(() async {
    await installer.dispose();
    await server.close();
    await root.delete(recursive: true);
  });

  File installed(String name) => File('${root.path}/regions/bauru/$name');

  test('catálogo com URL do manifesto relativa', () async {
    final catalog = await installer.fetchCatalog(server.url('catalog.json'));
    expect(catalog.entries.single.id, 'bauru');
    expect(catalog.entries.single.manifestUrl, server.url('bauru/manifest.json'));
    expect(catalog.entries.single.bounds.contains(const GeoPoint(latitude: -22.31, longitude: -49.06)), isTrue);
  });

  test('instala: baixa, confere sha256 e troca a pasta inteira, com progresso crescente', () async {
    final progress = <int>[];
    final sub = installer.updates.where((t) => t.phase == RegionTaskPhase.downloading).listen((t) => progress.add(t.receivedBytes));
    final manifest = await installer.install(entry());
    await sub.cancel();

    expect(manifest.id, 'bauru');
    expect(await installed('map.pmtiles').readAsBytes(), map);
    expect(await installed('routing.tar').readAsBytes(), routing);
    expect(await installed('manifest.json').exists(), isTrue);
    expect(await Directory('${root.path}/regions/.staging/bauru').exists(), isFalse);
    expect(progress, isNotEmpty);
    expect(progress, orderedEquals([...progress]..sort()));
    expect(progress.last, map.length + routing.length);
    expect(installer.tasks['bauru']!.phase, RegionTaskPhase.done);
    expect((await installer.verify('bauru')).ok, isTrue);
    expect(swaps, isEmpty, reason: 'primeira instalação não troca nada');
  });

  test('queda no meio: a segunda tentativa retoma com Range', () async {
    server
      ..dropPath = 'bauru/map.pmtiles'
      ..dropAfterBytes = 100 * 1024;
    await expectLater(
      installer.install(entry()),
      throwsA(isA<RegionInstallException>().having((e) => e.code, 'code', RegionInstallError.network)),
    );
    expect(await installed('manifest.json').exists(), isFalse, reason: 'nada instalado pela metade');

    await installer.install(entry());
    final ranged = server.requests.where((r) => r.path == 'bauru/map.pmtiles' && r.range != null).toList();
    expect(ranged, hasLength(1));
    expect(int.parse(RegExp(r'bytes=(\d+)-').firstMatch(ranged.single.range!)!.group(1)!), greaterThan(0));
    expect((await installer.verify('bauru')).ok, isTrue);
  });

  test('sha256 errado: não instala e apaga a parte ruim', () async {
    final bad = _manifest('bauru', map, routing);
    (bad['routing'] as Map)['sha256'] = '0' * 64;
    server.files['bauru/manifest.json'] = utf8.encode(jsonEncode(bad));
    await expectLater(
      installer.install(entry()),
      throwsA(isA<RegionInstallException>().having((e) => e.code, 'code', RegionInstallError.integrity)),
    );
    expect(await installed('manifest.json').exists(), isFalse);
    expect(await File('${root.path}/regions/.staging/bauru/routing.tar.part').exists(), isFalse);
  });

  test('motor de outra versão: recusa sem baixar', () async {
    await expectLater(
      installer.install(entry(engine: '3.8.2')),
      throwsA(isA<RegionInstallException>().having((e) => e.code, 'code', RegionInstallError.incompatible)),
    );
    expect(server.requests, isEmpty);
  });

  test('cancelar guarda a parte para retomar', () async {
    server.chunkDelay = const Duration(milliseconds: 5);
    final future = installer.install(entry());
    await installer.updates.firstWhere((t) => t.phase == RegionTaskPhase.downloading && t.receivedBytes > 20 * 1024);
    installer.cancel('bauru');
    await expectLater(
      future,
      throwsA(isA<RegionInstallException>().having((e) => e.code, 'code', RegionInstallError.cancelled)),
    );
    expect(installer.tasks['bauru']!.phase, RegionTaskPhase.cancelled);
    final part = File('${root.path}/regions/.staging/bauru/map.pmtiles.part');
    expect(await part.exists(), isTrue);
    expect(await part.length(), greaterThan(0));
  });

  test('cancelar no segundo arquivo: ao continuar, o primeiro (já conferido) não é baixado de novo', () async {
    server.chunkDelay = const Duration(milliseconds: 5);
    final future = installer.install(entry());
    await installer.updates.firstWhere((t) => t.file == 'routing.tar' && t.phase == RegionTaskPhase.downloading);
    installer.cancel('bauru');
    await expectLater(future, throwsA(isA<RegionInstallException>()));
    server
      ..chunkDelay = Duration.zero
      ..requests.clear();

    await installer.install(entry());
    expect(server.requests.map((r) => r.path), isNot(contains('bauru/map.pmtiles')));
    expect(server.requests.where((r) => r.path == 'bauru/routing.tar').single.range, isNotNull);
    expect((await installer.verify('bauru')).ok, isTrue);
  });

  test('atualização: só baixa o arquivo que mudou e fecha o motor antes da troca', () async {
    await installer.install(entry());
    server.requests.clear();

    final routing2 = _bytes(400 * 1024, 9);
    server.files['bauru/routing.tar'] = routing2;
    server.files['bauru/manifest.json'] =
        utf8.encode(jsonEncode(_manifest('bauru', map, routing2, builtAt: '2026-11-11T17:00:00+00:00')));
    final manifest = await installer.install(entry());

    expect(manifest.builtAt, DateTime.utc(2026, 11, 11, 17));
    expect(server.requests.map((r) => r.path), isNot(contains('bauru/map.pmtiles')));
    expect(await installed('routing.tar').readAsBytes(), routing2);
    expect(await installed('map.pmtiles').readAsBytes(), map);
    expect(swaps, ['bauru']);
    expect((await installer.verify('bauru')).ok, isTrue);
  });

  test('verificar acha arquivo corrompido; remover apaga tudo', () async {
    await installer.install(entry());
    final raf = await installed('routing.tar').open(mode: FileMode.append);
    await raf.setPosition(10);
    await raf.writeByte(0xAB ^ routing[10]);
    await raf.close();
    final report = await installer.verify('bauru');
    expect(report.mapOk, isTrue);
    expect(report.routingOk, isFalse);
    expect(report.problem, contains('rota'));

    expect(await installer.usedBytes(), greaterThan(map.length + routing.length - 1));
    await installer.remove('bauru');
    expect(await Directory('${root.path}/regions/bauru').exists(), isFalse);
    expect(await installer.usedBytes(), 0);
  });

  test('servidor fora do ar: erro de rede', () async {
    final url = server.url('catalog.json');
    await server.close();
    await expectLater(
      installer.fetchCatalog(url),
      throwsA(isA<RegionInstallException>().having((e) => e.code, 'code', RegionInstallError.network)),
    );
  });
}
