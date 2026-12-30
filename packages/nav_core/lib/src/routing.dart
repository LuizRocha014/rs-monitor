import 'dart:convert';

import 'geo.dart';
import 'polyline.dart';

/// Rota calculada pelo motor, já convertida para o domínio.
class RouteResult {
  const RouteResult({
    required this.geometry,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.engine,
    required this.calculatedAt,
  });

  final List<GeoPoint> geometry;
  final double distanceMeters;
  final double durationSeconds;

  /// Ex.: "valhalla 3.9.1 · bauru".
  final String engine;
  final DateTime calculatedAt;

  GeoPoint get origin => geometry.first;
  GeoPoint get destination => geometry.last;
}

/// Por que o motor não entregou uma rota. A interface mostra uma mensagem por código.
enum RoutingErrorCode {
  /// Nenhuma região instalada cobre a origem e o destino.
  noRegion,

  /// O motor não abriu (biblioteca nativa, configuração).
  engineInit,

  /// Pacote de rota ilegível ou de versão incompatível.
  corruptData,

  /// Não existe caminho de carro entre os pontos (ilha, via fechada, ponto longe de qualquer via).
  noRoute,

  /// Falha na ponte Flutter/Kotlin ou erro inesperado do motor.
  internal,
}

class RoutingException implements Exception {
  const RoutingException(this.code, this.message);

  final RoutingErrorCode code;
  final String message;

  @override
  String toString() => 'RoutingException(${code.name}: $message)';
}

/// Motor de rotas offline. Hoje o Valhalla (ponte Kotlin); o contrato permite trocar.
abstract interface class OfflineRoutingService {
  /// Abre o motor com os pacotes instalados. Pode ser chamado de novo depois de instalar ou remover regiões.
  Future<void> initialize();

  /// Lança [RoutingException].
  Future<RouteResult> calculateRoute({required GeoPoint origin, required GeoPoint destination, double? headingDegrees});

  /// Mesmo cálculo, a partir da posição atual. O rumo ajuda o motor a não mandar fazer retorno.
  Future<RouteResult> recalculateRoute({
    required GeoPoint currentPosition,
    required GeoPoint destination,
    double? headingDegrees,
  });

  Future<bool> isRegionAvailable(GeoPoint position);
}

/// Requisição e resposta do Valhalla (`/route`, JSON). Fica aqui, em Dart puro, para ser testada sem o celular.
abstract final class ValhallaJson {
  /// [headingDegrees] na origem: o Valhalla prefere arestas nesse sentido (tolerância de 45°).
  static String routeRequest(GeoPoint origin, GeoPoint destination, {double? headingDegrees}) => jsonEncode({
        'locations': [
          {
            'lat': origin.latitude,
            'lon': origin.longitude,
            'type': 'break',
            if (headingDegrees != null) 'heading': headingDegrees.round() % 360,
            if (headingDegrees != null) 'heading_tolerance': 45,
          },
          {'lat': destination.latitude, 'lon': destination.longitude, 'type': 'break'},
        ],
        'costing': 'auto',
        // Sem manobras: o app não faz turn-by-turn, só precisa da linha, da distância e do tempo.
        'directions_type': 'none',
        'units': 'kilometers',
      });

  /// Converte a resposta. Lança [RoutingException] se ela for um erro do Valhalla ou vier malformada.
  static RouteResult parseRoute(String json, {required String engine, required DateTime now}) {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException catch (e) {
      throw RoutingException(RoutingErrorCode.internal, 'Resposta do motor não é JSON: ${e.message}');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const RoutingException(RoutingErrorCode.internal, 'Resposta do motor em formato inesperado');
    }
    final error = parseError(decoded);
    if (error != null) throw error;

    final trip = decoded['trip'];
    if (trip is! Map<String, dynamic>) {
      throw const RoutingException(RoutingErrorCode.internal, 'Resposta sem "trip"');
    }
    final legs = trip['legs'];
    final summary = trip['summary'];
    if (legs is! List || legs.isEmpty || summary is! Map<String, dynamic>) {
      throw const RoutingException(RoutingErrorCode.internal, 'Resposta sem trechos ou resumo');
    }
    final geometry = <GeoPoint>[];
    for (final leg in legs) {
      final shape = (leg as Map<String, dynamic>)['shape'];
      if (shape is! String) throw const RoutingException(RoutingErrorCode.internal, 'Trecho sem geometria');
      final points = decodePolyline(shape);
      // O fim de um trecho é o começo do próximo: não repete o ponto.
      geometry.addAll(geometry.isNotEmpty && points.isNotEmpty && points.first == geometry.last ? points.skip(1) : points);
    }
    if (geometry.length < 2) throw const RoutingException(RoutingErrorCode.noRoute, 'Rota sem geometria');

    final units = trip['units'] as String? ?? 'kilometers';
    final length = (summary['length'] as num).toDouble();
    return RouteResult(
      geometry: List.unmodifiable(geometry),
      distanceMeters: units == 'miles' ? length * 1609.344 : length * 1000,
      durationSeconds: (summary['time'] as num).toDouble(),
      engine: engine,
      calculatedAt: now,
    );
  }

  /// Erro no formato do Valhalla (`error_code`, `error`). Nulo se não for erro.
  static RoutingException? parseError(Map<String, dynamic> json) {
    final code = json['error_code'];
    if (code is! num) return null;
    final message = '${json['error'] ?? 'erro $code'} (${code.toInt()})';
    return RoutingException(mapErrorCode(code.toInt()), message);
  }

  /// Códigos do Valhalla (baldr/errorcode_util): 1xx entrada, 2xx/3xx/4xx motor.
  static RoutingErrorCode mapErrorCode(int code) => switch (code) {
        // 171: nenhuma aresta perto do ponto (fora dos tiles instalados ou longe de via).
        170 || 171 || 172 => RoutingErrorCode.noRegion,
        // 442: sem caminho; 443: sem caminho com as restrições.
        440 || 441 || 442 || 443 => RoutingErrorCode.noRoute,
        _ => RoutingErrorCode.internal,
      };

  /// Configuração do motor a partir do modelo empacotado no app, apontando para o `routing.tar` da região.
  static String configFor(String template, {required String tileExtractPath, required String tileDir}) {
    final config = jsonDecode(template) as Map<String, dynamic>;
    final mjolnir = (config['mjolnir'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    mjolnir['tile_extract'] = tileExtractPath;
    mjolnir['tile_dir'] = tileDir;
    // Nada de tráfego, admins ou fusos no celular.
    mjolnir.remove('traffic_extract');
    mjolnir['admin'] = '';
    mjolnir['timezone'] = '';
    config['mjolnir'] = mjolnir;
    return jsonEncode(config);
  }
}
