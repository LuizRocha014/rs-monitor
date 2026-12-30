import 'geo.dart';

/// Leitura do GPS do celular, independente do pacote que a produziu.
///
/// A velocidade aqui é a do GPS. A da ECU fica no `VehicleSnapshot` do `obd_core`, e as duas nunca se misturam.
class VehicleLocation {
  const VehicleLocation({
    required this.position,
    required this.accuracyMeters,
    required this.timestamp,
    this.speedMps,
    this.headingDegrees,
  });

  final GeoPoint position;

  /// Raio de 68% de confiança, em metros.
  final double accuracyMeters;

  /// Momento do fix, segundo o receptor.
  final DateTime timestamp;

  /// Nulo quando o receptor não informa.
  final double? speedMps;

  /// 0 a 360, 0 = norte. Nulo quando o receptor não informa (parado, sem movimento suficiente).
  final double? headingDegrees;

  double? get speedKmh => speedMps == null ? null : speedMps! * 3.6;

  @override
  String toString() => 'VehicleLocation($position ±${accuracyMeters.toStringAsFixed(0)} m, '
      '${speedKmh?.toStringAsFixed(0) ?? '--'} km/h, ${headingDegrees?.toStringAsFixed(0) ?? '--'}°)';
}

/// Qualidade de uma leitura do GPS.
enum LocationQuality {
  /// Pode ser usada para tudo: marcador, desvio de rota e radares.
  good,

  /// Posição plausível, mas com precisão pior que o limite: vai para o marcador, não decide desvio.
  poorAccuracy,

  /// Chegou atrasada demais (fix antigo repetido, receptor travado).
  stale,

  /// Exigiria uma velocidade impossível desde a última leitura boa: reflexo de sinal, salto de célula.
  jump,

  /// Coordenada fora do mundo, NaN ou (0, 0).
  invalid;

  /// A leitura pode mover o marcador do veículo.
  bool get showable => this == good || this == poorAccuracy;
}

/// Limites para aceitar leituras do GPS. Os padrões vêm da especificação (seção 6.1) e devem ser revistos em campo.
class LocationFilterConfig {
  const LocationFilterConfig({
    this.maxAccuracyMeters = 25,
    this.maxAge = const Duration(seconds: 3),
    this.maxPlausibleSpeedMps = 80,
  });

  /// Acima disso, a leitura não decide desvio de rota.
  final double maxAccuracyMeters;

  /// Leitura mais velha que isso é descartada.
  final Duration maxAge;

  /// Cerca de 290 km/h: acima disso entre duas leituras, é salto.
  final double maxPlausibleSpeedMps;
}

/// Classifica leituras do GPS, lembrando a última aceita para detectar saltos.
class LocationFilter {
  LocationFilter([this.config = const LocationFilterConfig()]);

  final LocationFilterConfig config;
  VehicleLocation? _lastShowable;

  VehicleLocation? get lastShowable => _lastShowable;

  /// Classifica [loc] considerando o relógio [now]. Leituras exibíveis passam a ser a referência dos saltos.
  LocationQuality classify(VehicleLocation loc, {required DateTime now}) {
    final quality = _classify(loc, now);
    if (quality.showable) _lastShowable = loc;
    return quality;
  }

  LocationQuality _classify(VehicleLocation loc, DateTime now) {
    if (!loc.position.isValid || !loc.accuracyMeters.isFinite || loc.accuracyMeters < 0) {
      return LocationQuality.invalid;
    }
    if (now.difference(loc.timestamp) > config.maxAge) return LocationQuality.stale;

    final previous = _lastShowable;
    if (previous != null) {
      final dt = loc.timestamp.difference(previous.timestamp).inMilliseconds / 1000;
      if (dt <= 0) return LocationQuality.stale; // fora de ordem ou repetida
      // A incerteza das duas leituras pode explicar parte do deslocamento.
      final moved = distanceMeters(previous.position, loc.position) - previous.accuracyMeters - loc.accuracyMeters;
      if (moved > 0 && moved / dt > config.maxPlausibleSpeedMps) return LocationQuality.jump;
    }
    return loc.accuracyMeters > config.maxAccuracyMeters ? LocationQuality.poorAccuracy : LocationQuality.good;
  }

  void reset() => _lastShowable = null;
}

/// Estado do GPS para a interface.
enum GpsState {
  /// Ainda não pedimos ou estamos esperando o primeiro fix.
  searching,

  /// Leituras boas chegando.
  active,

  /// Leituras chegando, mas imprecisas.
  weak,

  /// Localização desligada no aparelho.
  serviceDisabled,

  /// O usuário negou a permissão.
  permissionDenied,

  /// Nenhuma leitura recente.
  unavailable,
}

/// Fonte de localização do veículo. Implementada no app (geolocator) e por fakes nos testes.
abstract interface class LocationService {
  /// Leituras já convertidas, sem filtragem. Quem consome decide com [LocationFilter].
  Stream<VehicleLocation> get locationStream;

  Stream<GpsState> get stateStream;

  GpsState get state;

  Future<VehicleLocation?> getCurrentLocation();

  /// Pede permissão se preciso e começa a publicar leituras (1 Hz).
  Future<void> startTracking();

  Future<void> stopTracking();
}
