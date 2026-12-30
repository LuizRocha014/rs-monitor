import 'dart:convert';
import 'dart:io';

import 'package:nav_core/nav_core.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Região instalada no aparelho: mapa visual, pacote de rota e manifesto (os dois últimos podem faltar nas
/// regiões antigas, só com mapa).
class LocalRegion {
  const LocalRegion({required this.id, required this.mapFile, this.routingFile, this.manifest});

  final String id;
  final File mapFile;
  final File? routingFile;
  final RegionManifest? manifest;

  String get label => (manifest?.name ?? id.replaceAll('_', ' ')).toUpperCase();

  /// Rota offline disponível e gerada por um Valhalla compatível com o do app.
  bool routingUsableWith(String engineVersion) =>
      routingFile != null && manifest != null && manifest!.routingCompatibleWith(engineVersion);

  bool covers(GeoPoint point) => manifest?.bounds.contains(point) ?? false;

  /// Área do retângulo em graus² (só para comparar regiões entre si).
  double get area {
    final b = manifest?.bounds;
    return b == null ? double.infinity : (b.north - b.south) * (b.east - b.west);
  }
}

/// Região para mostrar no mapa: a menor que contém [position] (mais detalhe, ex.: Bauru dentro de SP);
/// sem posição ou fora de todas, a maior (mais chance de cobrir para onde a pessoa vai).
LocalRegion? regionForMap(List<LocalRegion> regions, GeoPoint? position) {
  if (regions.isEmpty) return null;
  if (position != null) {
    final containing = regions.where((r) => r.covers(position)).toList()..sort((a, b) => a.area.compareTo(b.area));
    if (containing.isNotEmpty) return containing.first;
  }
  final sized = regions.where((r) => r.manifest != null).toList()..sort((a, b) => b.area.compareTo(a.area));
  return sized.isNotEmpty ? sized.first : regions.first;
}

/// Regiões ficam no armazenamento privado: `<files>/regions/<id>/{map.pmtiles, routing.tar, manifest.json}`.
///
/// Para desenvolvimento, `tools/offline_maps/push-region.ps1` copia `<id>.pmtiles`, `<id>.routing.tar` e
/// `<id>.manifest.json` para a pasta externa do app (`Android/data/<pacote>/files/`), e eles são movidos para lá na
/// abertura do mapa. Direto na raiz porque o app só enxerga, pelo FUSE, as pastas que ele mesmo criou: uma subpasta
/// criada pelo `adb shell` dá "Permission denied".
class LocalRegionStore {
  LocalRegionStore({Future<Directory> Function()? privateRoot, Future<Directory?> Function()? inboxRoot})
      : _privateRoot = privateRoot ?? getApplicationSupportDirectory,
        _inboxRoot = inboxRoot ?? getExternalStorageDirectory;

  static const mapFileName = 'map.pmtiles';
  static const routingFileName = 'routing.tar';
  static const manifestFileName = 'manifest.json';

  /// Sufixo na caixa de entrada → nome dentro da pasta da região. O manifesto vai por último: ele "confirma" o resto.
  static const _inboxSuffixes = {
    '.pmtiles': mapFileName,
    '.routing.tar': routingFileName,
    '.manifest.json': manifestFileName,
  };

  final Future<Directory> Function() _privateRoot;
  final Future<Directory?> Function() _inboxRoot;

  Future<Directory> regionsDir() async => Directory(p.join((await _privateRoot()).path, 'regions'));

  /// Diretório de trabalho do Valhalla (ele exige um `tile_dir`, mesmo lendo do tar).
  Future<Directory> valhallaWorkDir() async => Directory(p.join((await _privateRoot()).path, 'valhalla', 'tiles'));

  /// Move o que estiver na caixa de entrada e devolve as regiões com mapa, em ordem alfabética.
  Future<List<LocalRegion>> list() async {
    final regions = await regionsDir();
    await _importInbox(regions);
    if (!await regions.exists()) return const [];
    final found = <LocalRegion>[];
    await for (final dir in regions.list()) {
      if (dir is! Directory) continue;
      final map = File(p.join(dir.path, mapFileName));
      if (!await map.exists() || await map.length() == 0) continue;
      final routing = File(p.join(dir.path, routingFileName));
      found.add(LocalRegion(
        id: p.basename(dir.path),
        mapFile: map,
        routingFile: await routing.exists() ? routing : null,
        manifest: await _readManifest(File(p.join(dir.path, manifestFileName))),
      ));
    }
    found.sort((a, b) => a.id.compareTo(b.id));
    return found;
  }

  Future<RegionManifest?> _readManifest(File file) async {
    if (!await file.exists()) return null;
    try {
      final manifest = RegionManifest.fromJson(jsonDecode(await file.readAsString()) as Map<String, dynamic>);
      return manifest.format == RegionManifest.supportedFormat ? manifest : null;
    } on Object {
      return null; // manifesto ilegível: a região fica só com o mapa (a etapa 3 mostra o motivo)
    }
  }

  Future<void> _importInbox(Directory regions) async {
    final Directory? inbox;
    try {
      inbox = await _inboxRoot();
    } on Exception {
      return; // sem armazenamento externo: só não há o que importar
    }
    if (inbox == null || !await inbox.exists()) return;
    final List<FileSystemEntity> entries;
    try {
      entries = await inbox.list().toList();
    } on FileSystemException {
      return;
    }
    final files = entries.whereType<File>().toList()
      ..sort((a, b) => (a.path.endsWith('.manifest.json') ? 1 : 0).compareTo(b.path.endsWith('.manifest.json') ? 1 : 0));
    for (final source in files) {
      final name = p.basename(source.path);
      final suffix = _inboxSuffixes.keys.where(name.endsWith).fold<String?>(null, (a, b) => a == null || b.length > a.length ? b : a);
      if (suffix == null) continue;
      final id = name.substring(0, name.length - suffix.length);
      if (id.isEmpty) continue;
      final target = Directory(p.join(regions.path, id));
      try {
        await target.create(recursive: true);
        // Copia para um temporário e renomeia: um arquivo pela metade nunca fica com o nome final.
        final finalName = _inboxSuffixes[suffix]!;
        final partial = File(p.join(target.path, '$finalName.part'));
        await source.copy(partial.path);
        await partial.rename(p.join(target.path, finalName));
        await source.delete();
      } on FileSystemException {
        // Arquivo ainda sendo copiado ou sem permissão: tenta de novo na próxima abertura.
      }
    }
  }
}
