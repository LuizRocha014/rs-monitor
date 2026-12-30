import 'geo.dart';

/// Arquivo de um pacote de região (mapa ou rota).
class RegionFile {
  const RegionFile({required this.file, required this.bytes, required this.sha256});

  factory RegionFile.fromJson(Map<String, dynamic> json) => RegionFile(
        file: json['file'] as String,
        bytes: (json['bytes'] as num).toInt(),
        sha256: json['sha256'] as String,
      );

  final String file;
  final int bytes;
  final String sha256;
}

/// `manifest.json` gerado por `tools/offline_maps/build_region.py`.
class RegionManifest {
  const RegionManifest({
    required this.format,
    required this.id,
    required this.name,
    required this.bounds,
    required this.builtAt,
    required this.map,
    required this.routing,
    required this.routingEngineVersion,
  });

  /// Formato do manifesto que este app entende.
  static const supportedFormat = 1;

  factory RegionManifest.fromJson(Map<String, dynamic> json) {
    final b = json['bounds'] as Map<String, dynamic>;
    final routing = json['routing'] as Map<String, dynamic>;
    return RegionManifest(
      format: (json['format'] as num).toInt(),
      id: json['id'] as String,
      name: json['name'] as String,
      bounds: GeoBounds(
        south: (b['south'] as num).toDouble(),
        west: (b['west'] as num).toDouble(),
        north: (b['north'] as num).toDouble(),
        east: (b['east'] as num).toDouble(),
      ),
      builtAt: DateTime.parse(json['builtAt'] as String),
      map: RegionFile.fromJson(json['map'] as Map<String, dynamic>),
      routing: RegionFile.fromJson(routing),
      routingEngineVersion: routing['engineVersion'] as String,
    );
  }

  final int format;
  final String id;
  final String name;
  final GeoBounds bounds;
  final DateTime builtAt;
  final RegionFile map;
  final RegionFile routing;

  /// Versão do Valhalla que gerou o grafo.
  final String routingEngineVersion;

  /// O grafo do Valhalla muda de formato entre versões menores: exige a mesma `maior.menor` do motor do app.
  bool routingCompatibleWith(String engineVersion) => _minor(routingEngineVersion) == _minor(engineVersion);

  static String _minor(String v) => v.split('.').take(2).join('.');
}
