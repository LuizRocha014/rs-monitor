import 'geo.dart';

/// Resultado de busca de endereço ou lugar.
class GeocodingResult {
  const GeocodingResult({required this.title, required this.subtitle, required this.position, this.source = 'osm'});

  factory GeocodingResult.fromJson(Map<String, dynamic> json) => GeocodingResult(
        title: json['title'] as String,
        subtitle: json['subtitle'] as String? ?? '',
        position: GeoPoint(
          latitude: (json['lat'] as num).toDouble(),
          longitude: (json['lon'] as num).toDouble(),
        ),
        source: json['source'] as String? ?? 'osm',
      );

  /// Linha principal: "Rua Araújo Leite, 15-20" ou "Unesp".
  final String title;

  /// Bairro · cidade · UF.
  final String subtitle;
  final GeoPoint position;

  /// `osm` (Nominatim), `coords` (digitado) ou `recent`.
  final String source;

  Map<String, Object> toJson() => {
        'title': title,
        'subtitle': subtitle,
        'lat': position.latitude,
        'lon': position.longitude,
        'source': source,
      };

  GeocodingResult withSource(String value) =>
      GeocodingResult(title: title, subtitle: subtitle, position: position, source: value);
}

enum GeocodingError {
  /// Sem conexão: a busca de endereço não funciona offline.
  offline,

  /// Servidor recusou ou respondeu mal (inclui limite de uso).
  service,
}

class GeocodingException implements Exception {
  const GeocodingException(this.code, this.message);

  final GeocodingError code;
  final String message;

  @override
  String toString() => 'GeocodingException(${code.name}: $message)';
}

/// Busca de endereços. A implementação de rede fica em `io.dart` (`NominatimGeocoder`).
abstract interface class GeocodingService {
  /// [near] puxa os resultados para perto (não restringe).
  Future<List<GeocodingResult>> search(String query, {GeoPoint? near});
}

/// "-22.3246, -49.0731" (ou com ponto e vírgula, espaços, sinal) → ponto. Funciona sem internet.
GeoPoint? parseCoordinates(String text) {
  final m = RegExp(r'^\s*(-?\d{1,2}(?:[.,]\d+)?)\s*[,;\s]\s*(-?\d{1,3}(?:[.,]\d+)?)\s*$').firstMatch(text);
  if (m == null) return null;
  // Vírgula decimal só quando o separador entre os dois números não é vírgula ambígua.
  double? n(String s) => double.tryParse(s.replaceAll(',', '.'));
  final lat = n(m.group(1)!), lon = n(m.group(2)!);
  if (lat == null || lon == null) return null;
  final p = GeoPoint(latitude: lat, longitude: lon);
  return p.isValid ? p : null;
}

/// Monta título e subtítulo a partir do `address` do Nominatim (`addressdetails=1`).
GeocodingResult nominatimResult(Map<String, dynamic> item) {
  final address = (item['address'] as Map?)?.cast<String, dynamic>() ?? const {};
  String? a(String k) => (address[k] as String?)?.trim().isEmpty ?? true ? null : (address[k] as String).trim();
  final name = (item['name'] as String?)?.trim();
  final road = a('road') ?? a('pedestrian') ?? a('footway');
  final number = a('house_number');
  final street = road == null ? null : (number == null ? road : '$road, $number');
  final city = a('city') ?? a('town') ?? a('village') ?? a('municipality') ?? a('city_district');
  final district = a('suburb') ?? a('neighbourhood') ?? a('quarter');
  final state = _ufFromIso(a('ISO3166-2-lvl4')) ?? a('state');

  final String title;
  final List<String?> rest;
  if (name != null && name.isNotEmpty && name != road) {
    title = name;
    rest = [street, district, city, state];
  } else if (street != null) {
    title = street;
    rest = [district, city, state];
  } else {
    final display = (item['display_name'] as String? ?? '').split(',').map((s) => s.trim()).toList();
    title = display.isEmpty || display.first.isEmpty ? 'Sem nome' : display.first;
    rest = [display.length > 1 ? display.skip(1).take(3).join(', ') : null];
  }
  return GeocodingResult(
    title: title,
    subtitle: rest.whereType<String>().where((s) => s.isNotEmpty && s != title).toSet().join(' · '),
    position: GeoPoint(
      latitude: double.parse(item['lat'].toString()),
      longitude: double.parse(item['lon'].toString()),
    ),
  );
}

/// "BR-SP" → "SP".
String? _ufFromIso(String? iso) => iso != null && iso.startsWith('BR-') && iso.length == 5 ? iso.substring(3) : null;

/// O Nominatim devolve um resultado por trecho de via: mesmo título e subtítulo a menos de [radiusMeters] viram um só.
List<GeocodingResult> dedupeResults(List<GeocodingResult> results, {double radiusMeters = 300}) {
  final kept = <GeocodingResult>[];
  for (final r in results) {
    final duplicate = kept.any((k) =>
        k.title == r.title && k.subtitle == r.subtitle && distanceMeters(k.position, r.position) < radiusMeters);
    if (!duplicate) kept.add(r);
  }
  return kept;
}
