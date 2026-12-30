// Fonte única da ponte Dart ↔ Kotlin. Depois de mudar:
//   dart run pigeon --input pigeons/bridge.dart
import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartPackageName: 'rs_monitor',
    dartOut: 'lib/platform/bridge.g.dart',
    kotlinOut: 'android/app/src/main/kotlin/dev/rsmonitor/rs_monitor/bridge/Bridge.g.kt',
    kotlinOptions: KotlinOptions(package: 'dev.rsmonitor.rs_monitor.bridge', errorClassName: 'BridgeError'),
  ),
)
class BondedDevice {
  BondedDevice({required this.name, required this.address});

  String name;
  String address;
}

/// Texto da notificação do serviço em primeiro plano.
class ServiceNotice {
  ServiceNotice({required this.title, required this.text});

  String title;
  String text;
}

/// Um card do Painel no carro (o que a pessoa escolheu no celular).
class CarCard {
  CarCard({required this.key, required this.label, required this.unit, required this.decimals, required this.min, required this.max});

  String key;
  String label;
  String unit;
  int decimals;
  double min;
  double max;
}

/// Linha da tabela "Taxa de leitura" da Telemetria.
class CarRate {
  CarRate({required this.label, required this.target, required this.real, required this.late});

  String label;
  String target;
  String real;
  bool late;
}

/// Estado da tela de Performance.
class CarPerf {
  CarPerf({
    required this.kind,
    required this.state,
    required this.time,
    required this.detail,
    required this.speed,
    required this.runDates,
    required this.runMs,
  });

  /// "0–100 KM/H"
  String kind;

  /// idle, armed, running, finished, invalid
  String state;

  /// "8,6" ou "--"
  String time;
  String detail;
  String speed;
  List<String> runDates;
  List<int> runMs;
}

/// Estado pronto para exibir no Android Auto (textos já formatados).
class CarSnapshot {
  CarSnapshot({
    required this.connected,
    required this.status,
    required this.speed,
    required this.rpm,
    required this.coolant,
    required this.map,
    required this.dtcs,
    required this.recording,
    required this.rpmValue,
    required this.speedValue,
    required this.redline,
    required this.hz,
    required this.values,
    required this.stale,
    required this.shiftSpan,
    required this.accent,
    required this.cards,
    required this.rates,
    required this.perf,
    required this.running,
    required this.adapter,
    required this.protocol,
    required this.supported,
  });

  bool connected;
  String status;
  String speed;
  String rpm;
  String coolant;
  String map;
  String dtcs;
  bool recording;

  /// Valores crus para desenhar o conta-giros da capa (app de mídia).
  double rpmValue;
  double speedValue;
  int redline;
  String hz;

  /// Último valor de cada sensor com leitura (chave do PidDef: rpm, speed, coolant…), para o Painel desenhado.
  Map<String, double> values;

  /// Sensores com leitura atrasada.
  List<String> stale;
  int shiftSpan;

  /// Cor de destaque (ARGB).
  int accent;

  List<CarCard> cards;
  List<CarRate> rates;
  CarPerf perf;

  /// O app está tentando manter uma conexão (mesmo que ainda não tenha conseguido).
  bool running;

  /// "Simulador interno", "Bluetooth · OBDII"…
  String adapter;
  String protocol;

  /// "8 de 37"
  String supported;
}

class DtcItem {
  DtcItem({required this.code, required this.description, required this.status});

  String code;
  String description;
  String status;
}

enum CarAction {
  startRecording,
  stopRecording,
  refresh,
  readDtcs,
  armPerformance,
  cancelPerformance,
  nextPerformanceKind,
  connectSimulator,
  connectAdapter,
  disconnect,
}

/// Bluetooth Classic (SPP/RFCOMM): Dart chama, Kotlin executa.
@HostApi()
abstract class BtClassicHostApi {
  List<BondedDevice> bondedDevices();

  @async
  void connect(String address);

  void write(Uint8List bytes);

  void disconnect();
}

/// Bluetooth Classic: Kotlin entrega os bytes crus, sem interpretar.
@FlutterApi()
abstract class BtClassicFlutterApi {
  void onBytes(Uint8List bytes);

  void onDisconnected(String? reason);
}

@HostApi()
abstract class ServiceHostApi {
  void start(ServiceNotice notice);

  void update(ServiceNotice notice);

  void stop();
}

/// Android Auto: Dart empurra o estado, Kotlin desenha o template.
@HostApi()
abstract class CarHostApi {
  void publishSnapshot(CarSnapshot snapshot);

  void publishDtcs(List<DtcItem> dtcs);

  /// Estilo do mapa (o mesmo do celular, com o caminho do PMTiles da região). Só quando a região muda.
  void publishMapStyle(CarMapStyle style);

  /// Posição, rota e destino para o mapa do carro (~2 Hz com o mapa aberto).
  void publishNav(CarNavState nav);

  /// Resposta da busca (ou os recentes, com [query] vazia).
  void publishPlaces(String query, List<CarPlace> places, String? error);
}

@FlutterApi()
abstract class CarFlutterApi {
  void onCarScreenVisible(bool visible);

  void onAction(CarAction action);

  /// Página MAPA aberta/fechada na central: liga/solta o GPS e a publicação da navegação.
  void onMapVisible(bool visible);

  /// Busca confirmada no teclado da central. Vazia = pedir os recentes.
  void onSearch(String query);

  void onPlaceChosen(CarPlace place);

  void onClearRoute();
}

/// Estilo do mapa para o MapLibre nativo do Android Auto.
class CarMapStyle {
  CarMapStyle({required this.regionId, required this.regionLabel, required this.styleJson});

  String regionId;
  String regionLabel;
  String styleJson;
}

/// Navegação para o mapa do carro. A linha da rota (polyline6) só vem quando [routeVersion] muda.
class CarNavState {
  CarNavState({
    required this.gpsOk,
    required this.gpsText,
    this.lat,
    this.lon,
    required this.heading,
    required this.weak,
    this.speedKmh,
    required this.routeVersion,
    this.routePolyline6,
    this.destLat,
    this.destLon,
    this.destLabel,
    this.distanceText,
    this.durationText,
    required this.routing,
    this.routeError,
    required this.hasRegion,
  });

  bool gpsOk;
  String gpsText;
  double? lat;
  double? lon;
  double heading;
  bool weak;
  double? speedKmh;
  int routeVersion;
  String? routePolyline6;
  double? destLat;
  double? destLon;
  String? destLabel;
  String? distanceText;
  String? durationText;
  bool routing;
  String? routeError;
  bool hasRegion;
}

/// Destino oferecido na busca da central.
class CarPlace {
  CarPlace({required this.title, required this.subtitle, required this.lat, required this.lon, required this.source});

  String title;
  String subtitle;
  double lat;
  double lon;

  /// `osm`, `coords` ou `recent`.
  String source;
}

/// Resposta do motor de rotas. Nada atravessa a ponte como exceção: erro vem com código.
class RoutingReply {
  RoutingReply({required this.ok, this.code, this.message, this.json});

  bool ok;

  /// Quando `ok` é falso: ENGINE_INIT, CORRUPT_DATA, VALHALLA (erro do motor, detalhe em `json`) ou INTERNAL.
  String? code;
  String? message;

  /// JSON cru do Valhalla: a rota, ou `{"error_code", "error"}` quando o motor recusa.
  String? json;
}

/// Valhalla Mobile (roteamento offline). O Kotlin só repassa JSON numa thread dedicada; o Dart monta e converte.
@HostApi()
abstract class RoutingHostApi {
  /// Grava a configuração e abre o motor (fecha o anterior).
  @async
  RoutingReply open(String configJson);

  @async
  RoutingReply route(String requestJson);

  @async
  void close();
}

/// Avisos da Activity para o Dart. O motor Flutter é único e sobrevive à tela: quando uma Activity nova se liga a
/// ele (app reaberto depois de "voltar"), views nativas (mapa) e plugins presos à Activity antiga (GPS) precisam
/// ser refeitos.
@FlutterApi()
abstract class HostActivityFlutterApi {
  void onActivityAttached();
}

/// Arquivos grandes (pacotes de região): sha256 no Kotlin, com as instruções SHA do processador.
@HostApi()
abstract class FileHashHostApi {
  /// Hexadecimal minúsculo. Lança BridgeError("hash_failed") se não conseguir ler.
  @async
  String sha256(String path);
}
