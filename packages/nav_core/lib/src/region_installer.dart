import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';

import 'geo.dart';
import 'regions.dart';

/// Uma região oferecida pelo catálogo (`catalog.json`, gerado por `tools/offline_maps/build_region.py`).
class RegionCatalogEntry {
  const RegionCatalogEntry({
    required this.id,
    required this.name,
    required this.bounds,
    required this.builtAt,
    required this.bytes,
    required this.engineVersion,
    required this.manifestUrl,
  });

  final String id;
  final String name;
  final GeoBounds bounds;
  final DateTime builtAt;

  /// Mapa + rota.
  final int bytes;
  final String engineVersion;
  final Uri manifestUrl;
}

class RegionCatalog {
  const RegionCatalog({required this.generatedAt, required this.entries});

  /// [base] é a URL do próprio catálogo: os caminhos dos manifestos são relativos a ela.
  factory RegionCatalog.parse(String json, Uri base) {
    final Map<String, dynamic> data;
    try {
      data = jsonDecode(json) as Map<String, dynamic>;
    } on Object catch (e) {
      throw RegionInstallException(RegionInstallError.badManifest, 'Catálogo ilegível: $e');
    }
    if (data['format'] != RegionManifest.supportedFormat) {
      throw RegionInstallException(RegionInstallError.incompatible, 'Catálogo no formato ${data['format']}, o app lê o ${RegionManifest.supportedFormat}');
    }
    final entries = [
      for (final e in (data['regions'] as List).cast<Map<String, dynamic>>())
        RegionCatalogEntry(
          id: e['id'] as String,
          name: e['name'] as String,
          bounds: _bounds(e['bounds'] as Map<String, dynamic>),
          builtAt: DateTime.parse(e['builtAt'] as String),
          bytes: (e['bytes'] as num).toInt(),
          engineVersion: e['engineVersion'] as String,
          manifestUrl: base.resolve(e['manifest'] as String),
        ),
    ];
    return RegionCatalog(generatedAt: DateTime.tryParse(data['generatedAt'] as String? ?? ''), entries: entries);
  }

  final DateTime? generatedAt;
  final List<RegionCatalogEntry> entries;
}

GeoBounds _bounds(Map<String, dynamic> b) => GeoBounds(
      south: (b['south'] as num).toDouble(),
      west: (b['west'] as num).toDouble(),
      north: (b['north'] as num).toDouble(),
      east: (b['east'] as num).toDouble(),
    );

enum RegionInstallError {
  /// Sem conexão, servidor fora, HTTP ≠ 200/206.
  network,

  /// Pacote de outra versão do motor ou do formato do manifesto.
  incompatible,

  /// Tamanho ou sha256 diferente do manifesto.
  integrity,

  /// Sem espaço ou sem permissão de escrita.
  storage,

  /// Manifesto ou catálogo ilegível.
  badManifest,

  cancelled,
}

class RegionInstallException implements Exception {
  const RegionInstallException(this.code, this.message);

  final RegionInstallError code;
  final String message;

  @override
  String toString() => 'RegionInstallException(${code.name}: $message)';
}

enum RegionTaskPhase { manifest, downloading, verifying, installing, done, failed, cancelled }

/// Andamento de uma instalação, para a tela.
class RegionTask {
  const RegionTask({
    required this.regionId,
    required this.phase,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.file,
    this.error,
  });

  final String regionId;
  final RegionTaskPhase phase;
  final int receivedBytes;
  final int totalBytes;

  /// Arquivo em andamento (`map.pmtiles`, `routing.tar`).
  final String? file;
  final RegionInstallException? error;

  bool get active => phase != RegionTaskPhase.done && phase != RegionTaskPhase.failed && phase != RegionTaskPhase.cancelled;
  double get fraction => totalBytes == 0 ? 0 : (receivedBytes / totalBytes).clamp(0, 1).toDouble();
}

/// Resultado de "Verificar integridade".
class RegionIntegrity {
  const RegionIntegrity({required this.mapOk, required this.routingOk, this.problem});

  final bool mapOk;
  final bool routingOk;
  final String? problem;

  bool get ok => mapOk && routingOk;
}

/// Baixa, verifica e instala pacotes de região em `<regionsDir>/<id>/{map.pmtiles, routing.tar, manifest.json}`.
///
/// - Download por arquivo em `<regionsDir>/.staging/<id>/<arquivo>.part`, com retomada por `Range`.
/// - A região só aparece instalada quando os dois arquivos passam no tamanho e no sha256: a troca é por renomeação
///   da pasta inteira, e o manifesto é o último arquivo escrito.
/// - Na atualização, arquivo com o mesmo sha256 do instalado não é baixado de novo.
class RegionInstaller {
  RegionInstaller({
    required this.regionsDir,
    required this.engineVersion,
    HttpClient Function()? httpClient,
    this.beforeSwap,
    this.userAgent = 'RS Monitor',
    Future<String> Function(String path)? hasher,
  })  : _http = httpClient ?? HttpClient.new,
        _sha256 = hasher ?? sha256OfFile;

  final Directory regionsDir;

  /// Versão do Valhalla do app: pacotes de outra `maior.menor` são recusados antes de baixar.
  final String engineVersion;
  final HttpClient Function() _http;

  /// Chamado antes de trocar a pasta de uma região que já existe (ex.: fechar o motor de rotas que lê o tar).
  final Future<void> Function(String regionId)? beforeSwap;
  final String userAgent;

  /// sha256 em hexadecimal. No celular o app passa o nativo (Kotlin, com as instruções SHA do ARMv8): o do pacote
  /// `crypto` é Dart puro e leva minutos para 1 GB.
  final Future<String> Function(String path) _sha256;

  static const mapFileName = 'map.pmtiles';
  static const routingFileName = 'routing.tar';
  static const manifestFileName = 'manifest.json';

  final _updates = StreamController<RegionTask>.broadcast();
  final _tasks = <String, RegionTask>{};
  final _cancels = <String, _CancelToken>{};

  Stream<RegionTask> get updates => _updates.stream;
  Map<String, RegionTask> get tasks => Map.unmodifiable(_tasks);

  Directory _staging(String id) => Directory('${regionsDir.path}/.staging/$id');
  Directory _installed(String id) => Directory('${regionsDir.path}/$id');

  void _emit(RegionTask task) {
    _tasks[task.regionId] = task;
    _updates.add(task);
  }

  Future<RegionCatalog> fetchCatalog(Uri url) async =>
      RegionCatalog.parse(await _getText(url, _CancelToken()), url);

  /// Manifesto instalado de uma região, ou nulo.
  Future<RegionManifest?> installedManifest(String id) async {
    final file = File('${_installed(id).path}/$manifestFileName');
    if (!await file.exists()) return null;
    try {
      return RegionManifest.fromJson(jsonDecode(await file.readAsString()) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  void cancel(String id) => _cancels[id]?.cancel();

  /// Instala ou atualiza. Lança [RegionInstallException]; o andamento sai em [updates].
  Future<RegionManifest> install(RegionCatalogEntry entry) async {
    final id = entry.id;
    if (_cancels.containsKey(id)) throw RegionInstallException(RegionInstallError.storage, 'Já há um download de $id');
    final token = _cancels[id] = _CancelToken();
    try {
      final manifest = await _install(entry, token);
      _emit(RegionTask(regionId: id, phase: RegionTaskPhase.done, receivedBytes: 1, totalBytes: 1));
      return manifest;
    } on RegionInstallException catch (e) {
      final task = _tasks[id];
      _emit(RegionTask(
        regionId: id,
        phase: e.code == RegionInstallError.cancelled ? RegionTaskPhase.cancelled : RegionTaskPhase.failed,
        receivedBytes: task?.receivedBytes ?? 0,
        totalBytes: task?.totalBytes ?? 0,
        error: e,
      ));
      rethrow;
    } finally {
      _cancels.remove(id);
    }
  }

  Future<RegionManifest> _install(RegionCatalogEntry entry, _CancelToken token) async {
    final id = entry.id;
    _emit(RegionTask(regionId: id, phase: RegionTaskPhase.manifest));
    if (!_sameMinor(entry.engineVersion, engineVersion)) {
      throw RegionInstallException(
          RegionInstallError.incompatible, 'Pacote para o Valhalla ${entry.engineVersion}; o app usa o $engineVersion');
    }
    final manifestText = await _getText(entry.manifestUrl, token);
    final RegionManifest manifest;
    try {
      manifest = RegionManifest.fromJson(jsonDecode(manifestText) as Map<String, dynamic>);
    } on Object catch (e) {
      throw RegionInstallException(RegionInstallError.badManifest, 'Manifesto ilegível: $e');
    }
    if (manifest.format != RegionManifest.supportedFormat) {
      throw RegionInstallException(RegionInstallError.incompatible, 'Manifesto no formato ${manifest.format}');
    }
    if (!manifest.routingCompatibleWith(engineVersion)) {
      throw RegionInstallException(RegionInstallError.incompatible,
          'Rota gerada pelo Valhalla ${manifest.routingEngineVersion}; o app usa o $engineVersion');
    }
    if (manifest.id != id) throw RegionInstallException(RegionInstallError.badManifest, 'Manifesto de ${manifest.id}, esperado $id');

    final staging = _staging(id);
    await _resetStagingIfOtherVersion(staging, manifestText);
    await staging.create(recursive: true);
    await File('${staging.path}/$manifestFileName.next').writeAsString(manifestText, flush: true);

    final installed = await installedManifest(id);
    final files = [
      (name: mapFileName, spec: manifest.map, reuse: installed?.map.sha256 == manifest.map.sha256),
      (name: routingFileName, spec: manifest.routing, reuse: installed?.routing.sha256 == manifest.routing.sha256),
    ];
    final toDownload = files.where((f) => !f.reuse || !File('${_installed(id).path}/${f.name}').existsSync()).toList();
    final total = toDownload.fold<int>(0, (a, f) => a + f.spec.bytes);
    var doneBefore = 0;

    for (final f in toDownload) {
      // Já baixado e conferido numa tentativa anterior (o manifesto é o mesmo, senão o staging teria sido zerado).
      final done = File('${staging.path}/${f.name}');
      if (await done.exists() && await done.length() == f.spec.bytes) {
        doneBefore += f.spec.bytes;
        continue;
      }
      final part = File('${staging.path}/${f.name}.part');
      final url = entry.manifestUrl.resolve(f.spec.file);
      await _download(url, part, f.spec.bytes, token, (received) {
        _emit(RegionTask(
          regionId: id,
          phase: RegionTaskPhase.downloading,
          receivedBytes: doneBefore + received,
          totalBytes: total,
          file: f.name,
        ));
      });
      _emit(RegionTask(regionId: id, phase: RegionTaskPhase.verifying, receivedBytes: doneBefore + f.spec.bytes, totalBytes: total, file: f.name));
      final digest = await _sha256(part.path);
      if (digest != f.spec.sha256) {
        await part.delete();
        throw RegionInstallException(RegionInstallError.integrity, '${f.name}: sha256 não confere (baixe de novo)');
      }
      if (token.cancelled) throw const RegionInstallException(RegionInstallError.cancelled, 'Cancelado');
      await part.rename('${staging.path}/${f.name}');
      doneBefore += f.spec.bytes;
    }

    _emit(RegionTask(regionId: id, phase: RegionTaskPhase.installing, receivedBytes: total, totalBytes: total));
    await _swap(id, staging, files.where((f) => !toDownload.contains(f)).map((f) => f.name).toList(), manifestText);
    return manifest;
  }

  /// Download anterior de outra versão do pacote: as partes não servem mais.
  Future<void> _resetStagingIfOtherVersion(Directory staging, String manifestText) async {
    final previous = File('${staging.path}/$manifestFileName.next');
    if (await previous.exists() && await previous.readAsString() != manifestText) {
      await staging.delete(recursive: true);
    }
  }

  Future<void> _swap(String id, Directory staging, List<String> reused, String manifestText) async {
    final target = _installed(id);
    try {
      if (await target.exists()) {
        await beforeSwap?.call(id);
        // Arquivos iguais aos instalados mudam de pasta em vez de serem copiados.
        for (final name in reused) {
          await File('${target.path}/$name').rename('${staging.path}/$name');
        }
        final old = Directory('${regionsDir.path}/.old-$id-${DateTime.now().microsecondsSinceEpoch}');
        await target.rename(old.path);
        await staging.rename(target.path);
        await old.delete(recursive: true);
      } else {
        await staging.rename(target.path);
      }
      // Por último: com o manifesto no lugar, a região está instalada.
      await File('${target.path}/$manifestFileName.next').rename('${target.path}/$manifestFileName');
    } on FileSystemException catch (e) {
      throw RegionInstallException(RegionInstallError.storage, 'Falha ao instalar: ${e.osError?.message ?? e.message}');
    }
  }

  Future<void> _download(Uri url, File part, int expected, _CancelToken token, void Function(int) onProgress) async {
    var have = await part.exists() ? await part.length() : 0;
    if (have > expected) {
      await part.delete();
      have = 0;
    }
    if (have == expected) {
      onProgress(have);
      return;
    }
    final client = _http();
    token.onCancel = () => client.close(force: true);
    IOSink? sink;
    try {
      final request = await client.getUrl(url);
      request.headers.set(HttpHeaders.userAgentHeader, userAgent);
      if (have > 0) request.headers.set(HttpHeaders.rangeHeader, 'bytes=$have-');
      final response = await request.close();
      if (response.statusCode == HttpStatus.ok) {
        have = 0; // servidor ignorou o Range: recomeça
      } else if (response.statusCode != HttpStatus.partialContent) {
        await response.drain<void>();
        throw RegionInstallException(RegionInstallError.network, 'HTTP ${response.statusCode} em ${url.pathSegments.last}');
      }
      sink = part.openWrite(mode: have > 0 ? FileMode.append : FileMode.write);
      var lastReport = DateTime.fromMillisecondsSinceEpoch(0);
      await for (final chunk in response) {
        sink.add(chunk);
        have += chunk.length;
        final now = DateTime.now();
        if (now.difference(lastReport).inMilliseconds >= 250) {
          lastReport = now;
          onProgress(have);
        }
      }
      await sink.flush();
      onProgress(have);
    } on RegionInstallException {
      rethrow;
    } on FileSystemException catch (e) {
      throw RegionInstallException(RegionInstallError.storage, e.osError?.message ?? e.message);
    } on Object catch (e) {
      if (token.cancelled) throw const RegionInstallException(RegionInstallError.cancelled, 'Cancelado');
      throw RegionInstallException(RegionInstallError.network, 'Conexão interrompida: $e');
    } finally {
      await sink?.close();
      token.onCancel = null;
      client.close(force: true);
    }
    if (token.cancelled) throw const RegionInstallException(RegionInstallError.cancelled, 'Cancelado');
    if (have != expected) {
      throw RegionInstallException(RegionInstallError.network, '${part.uri.pathSegments.last}: $have de $expected bytes');
    }
  }

  Future<String> _getText(Uri url, _CancelToken token) async {
    final client = _http()..connectionTimeout = const Duration(seconds: 15);
    token.onCancel = () => client.close(force: true);
    try {
      final request = await client.getUrl(url);
      request.headers.set(HttpHeaders.userAgentHeader, userAgent);
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw RegionInstallException(RegionInstallError.network, 'HTTP ${response.statusCode} em $url');
      }
      return body;
    } on RegionInstallException {
      rethrow;
    } on Object catch (e) {
      if (token.cancelled) throw const RegionInstallException(RegionInstallError.cancelled, 'Cancelado');
      throw RegionInstallException(RegionInstallError.network, 'Sem acesso a $url: $e');
    } finally {
      token.onCancel = null;
      client.close(force: true);
    }
  }

  /// Confere tamanho e sha256 dos arquivos instalados contra o manifesto (lê tudo: segundos para 1 GB).
  Future<RegionIntegrity> verify(String id) async {
    final manifest = await installedManifest(id);
    if (manifest == null) return const RegionIntegrity(mapOk: false, routingOk: false, problem: 'Manifesto ausente ou ilegível');
    Future<bool> check(RegionFile spec, String name) async {
      final file = File('${_installed(id).path}/$name');
      if (!await file.exists() || await file.length() != spec.bytes) return false;
      return await _sha256(file.path) == spec.sha256;
    }

    final mapOk = await check(manifest.map, mapFileName);
    final routingOk = await check(manifest.routing, routingFileName);
    return RegionIntegrity(
      mapOk: mapOk,
      routingOk: routingOk,
      problem: mapOk && routingOk ? null : [if (!mapOk) 'mapa', if (!routingOk) 'rota'].join(' e ') + ' corrompido(s)',
    );
  }

  /// Remove a região instalada e qualquer download parcial dela.
  Future<void> remove(String id) async {
    cancel(id);
    await beforeSwap?.call(id);
    for (final dir in [_installed(id), _staging(id)]) {
      if (await dir.exists()) await dir.delete(recursive: true);
    }
    _tasks.remove(id);
  }

  /// Bytes ocupados pelas regiões (instaladas + partes).
  Future<int> usedBytes() async {
    if (!await regionsDir.exists()) return 0;
    var total = 0;
    try {
      await for (final e in regionsDir.list(recursive: true)) {
        if (e is! File) continue;
        try {
          total += await e.length();
        } on FileSystemException {
          // Parte de download renomeada no meio da contagem: entra na próxima.
        }
      }
    } on FileSystemException {
      // Pasta trocada no meio (instalação): conta o que deu.
    }
    return total;
  }

  /// Sobras de uma troca interrompida (`.old-*`). As partes em `.staging` ficam para retomar.
  Future<void> cleanup() async {
    if (!await regionsDir.exists()) return;
    await for (final e in regionsDir.list()) {
      if (e is Directory && e.uri.pathSegments.where((s) => s.isNotEmpty).last.startsWith('.old-')) {
        await e.delete(recursive: true);
      }
    }
  }

  Future<void> dispose() async {
    for (final t in _cancels.values) {
      t.cancel();
    }
    await _updates.close();
  }
}

/// sha256 em hexadecimal, calculado num isolate (1 GB não pode travar a interface).
Future<String> sha256OfFile(String path) =>
    Isolate.run(() async => (await sha256.bind(File(path).openRead()).first).toString());

bool _sameMinor(String a, String b) => a.split('.').take(2).join('.') == b.split('.').take(2).join('.');

class _CancelToken {
  bool cancelled = false;
  void Function()? onCancel;

  void cancel() {
    cancelled = true;
    onCancel?.call();
  }
}
