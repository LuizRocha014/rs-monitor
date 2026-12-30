import 'dart:convert';
import 'dart:io';

import 'package:nav_core/io.dart';
import 'package:nav_core/nav_core.dart';
import 'package:test/test.dart';

void main() {
  group('coordenadas digitadas (offline)', () {
    test('formatos aceitos', () {
      expect(parseCoordinates('-22.3246, -49.0731'), const GeoPoint(latitude: -22.3246, longitude: -49.0731));
      expect(parseCoordinates('-22.3246 -49.0731'), const GeoPoint(latitude: -22.3246, longitude: -49.0731));
      expect(parseCoordinates('-22,3246; -49,0731'), const GeoPoint(latitude: -22.3246, longitude: -49.0731));
      expect(parseCoordinates('  -23.55,-46.63  '), const GeoPoint(latitude: -23.55, longitude: -46.63));
    });

    test('texto comum e coordenada impossível não são coordenadas', () {
      expect(parseCoordinates('Rua Araújo Leite 15'), isNull);
      expect(parseCoordinates('95, 10'), isNull);
      expect(parseCoordinates('0, 0'), isNull);
    });
  });

  group('resposta real do Nominatim', () {
    List<Map<String, dynamic>> fixture(String name) =>
        (jsonDecode(File('test/fixtures/$name').readAsStringSync()) as List).cast<Map<String, dynamic>>();

    test('endereço com número: rua, número, bairro, cidade e UF', () {
      final r = nominatimResult(fixture('nominatim_paulista.json').single);
      expect(r.title, 'Avenida Paulista, 1000');
      expect(r.subtitle, contains('São Paulo'));
      expect(r.subtitle, endsWith('SP'));
      expect(distanceMeters(r.position, const GeoPoint(latitude: -23.565, longitude: -46.652)), lessThan(1500));
    });

    test('lugar com nome e trechos repetidos da mesma via viram um só', () {
      final results = dedupeResults(fixture('nominatim_unesp.json').map(nominatimResult).toList());
      expect(results.first.title, 'Bosque da UNESP');
      expect(results.first.subtitle, contains('Bauru'));
      expect(results.where((r) => r.title == 'Trilha da Unesp'), hasLength(1));
    });
  });

  group('cliente', () {
    late HttpServer server;
    final hits = <HttpRequest>[];
    var status = 200;

    setUp(() async {
      hits.clear();
      status = 200;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        hits.add(req);
        req.response.statusCode = status;
        req.response.write(File('test/fixtures/nominatim_paulista.json').readAsStringSync());
        await req.response.close();
      });
    });
    tearDown(() => server.close(force: true));

    NominatimGeocoder geocoder() =>
        NominatimGeocoder(endpoint: Uri.parse('http://127.0.0.1:${server.port}/search'), minInterval: const Duration(milliseconds: 300));

    test('identifica o app, pede pt-BR no Brasil e puxa para perto', () async {
      final results = await geocoder().search('Avenida Paulista 1000', near: const GeoPoint(latitude: -22.32, longitude: -49.07));
      expect(results.single.title, 'Avenida Paulista, 1000');
      final req = hits.single;
      expect(req.headers.value(HttpHeaders.userAgentHeader), startsWith('RS-Monitor/'));
      expect(req.uri.queryParameters['countrycodes'], 'br');
      expect(req.uri.queryParameters['accept-language'], 'pt-BR');
      expect(req.uri.queryParameters['viewbox'], isNotNull);
      expect(req.uri.queryParameters['bounded'], '0');
    });

    test('cache: a mesma busca não vai à rede de novo', () async {
      final g = geocoder();
      await g.search('Avenida Paulista 1000');
      await g.search('avenida paulista 1000 ');
      expect(g.requests, 1);
    });

    test('no máximo uma requisição por intervalo', () async {
      final g = geocoder();
      final watch = Stopwatch()..start();
      await Future.wait([g.search('a'), g.search('b'), g.search('c')]);
      expect(hits, hasLength(3));
      expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(2 * 300 - 20));
    });

    test('limite de uso (429) e sem rede viram erros com código', () async {
      status = 429;
      await expectLater(geocoder().search('x'),
          throwsA(isA<GeocodingException>().having((e) => e.code, 'code', GeocodingError.service)));
      final port = server.port;
      await server.close(force: true);
      await expectLater(
        NominatimGeocoder(endpoint: Uri.parse('http://127.0.0.1:$port/search')).search('x'),
        throwsA(isA<GeocodingException>().having((e) => e.code, 'code', GeocodingError.offline)),
      );
    });
  });
}
