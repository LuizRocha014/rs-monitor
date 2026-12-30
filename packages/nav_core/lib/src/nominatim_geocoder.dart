import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'geo.dart';
import 'geocoding.dart';

/// Busca de endereços no Nominatim (OpenStreetMap), seguindo a política de uso:
/// - uma requisição por segundo no máximo (fila aqui dentro);
/// - User-Agent próprio, identificando o app;
/// - **sem autocompletar**: o app só chama ao confirmar a busca;
/// - resultados em cache (mesma busca no mesmo lugar não vai à rede de novo).
///
/// Precisa de internet. Sem rede lança [GeocodingException] com [GeocodingError.offline].
class NominatimGeocoder implements GeocodingService {
  NominatimGeocoder({
    Uri? endpoint,
    HttpClient Function()? httpClient,
    // Cabeçalho HTTP só aceita ASCII.
    this.userAgent = 'RS-Monitor/0.9 (personal offline navigation app)',
    this.minInterval = const Duration(seconds: 1),
    this.countryCodes = 'br',
    this.language = 'pt-BR',
    this.limit = 8,
  })  : endpoint = endpoint ?? Uri.parse('https://nominatim.openstreetmap.org/search'),
        _http = httpClient ?? HttpClient.new;

  final Uri endpoint;
  final HttpClient Function() _http;
  final String userAgent;
  final Duration minInterval;
  final String countryCodes;
  final String language;
  final int limit;

  final _cache = <String, List<GeocodingResult>>{};
  Future<void> _queue = Future.value();
  DateTime _lastRequest = DateTime.fromMillisecondsSinceEpoch(0);

  /// Requisições que foram de fato à rede (para teste e diagnóstico).
  int requests = 0;

  @override
  Future<List<GeocodingResult>> search(String query, {GeoPoint? near}) {
    final q = query.trim();
    if (q.isEmpty) return Future.value(const []);
    // Cache por texto e por região de ~10 km (o viés de proximidade muda pouco dentro disso).
    final key = '${q.toLowerCase()}|${near == null ? '-' : '${(near.latitude * 10).round()},${(near.longitude * 10).round()}'}';
    final cached = _cache[key];
    if (cached != null) return Future.value(cached);

    final result = _queue.then((_) async {
      final wait = minInterval - DateTime.now().difference(_lastRequest);
      if (wait > Duration.zero) await Future<void>.delayed(wait);
      _lastRequest = DateTime.now();
      final list = await _fetch(q, near);
      _cache[key] = list;
      return list;
    });
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<List<GeocodingResult>> _fetch(String q, GeoPoint? near) async {
    final params = <String, String>{
      'q': q,
      'format': 'jsonv2',
      'addressdetails': '1',
      'limit': '$limit',
      'countrycodes': countryCodes,
      'accept-language': language,
      if (near != null) ...{
        // Caixa de ~110 km em volta: só puxa a ordem, não esconde o resto (bounded=0).
        'viewbox': '${near.longitude - 1},${near.latitude + 1},${near.longitude + 1},${near.latitude - 1}',
        'bounded': '0',
      },
    };
    final uri = endpoint.replace(queryParameters: params);
    final client = _http()..connectionTimeout = const Duration(seconds: 10);
    try {
      requests++;
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.userAgentHeader, userAgent);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(const Duration(seconds: 15));
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode == 429 || response.statusCode == 403) {
        throw const GeocodingException(GeocodingError.service, 'Limite de uso da busca atingido; tente em alguns minutos');
      }
      if (response.statusCode != HttpStatus.ok) {
        throw GeocodingException(GeocodingError.service, 'Busca respondeu HTTP ${response.statusCode}');
      }
      final decoded = jsonDecode(body);
      if (decoded is! List) throw const GeocodingException(GeocodingError.service, 'Resposta da busca em formato inesperado');
      return dedupeResults([
        for (final item in decoded.cast<Map<String, dynamic>>())
          if (item['lat'] != null && item['lon'] != null) nominatimResult(item),
      ]);
    } on GeocodingException {
      rethrow;
    } on SocketException catch (e) {
      throw GeocodingException(GeocodingError.offline, 'Sem conexão: ${e.osError?.message ?? e.message}');
    } on HandshakeException catch (e) {
      throw GeocodingException(GeocodingError.offline, 'Sem conexão segura: ${e.message}');
    } on TimeoutException {
      throw const GeocodingException(GeocodingError.offline, 'A busca não respondeu (conexão lenta ou ausente)');
    } on FormatException catch (e) {
      throw GeocodingException(GeocodingError.service, 'Resposta ilegível: ${e.message}');
    } on HttpException catch (e) {
      throw GeocodingException(GeocodingError.offline, 'Conexão interrompida: ${e.message}');
    } finally {
      client.close(force: true);
    }
  }
}
