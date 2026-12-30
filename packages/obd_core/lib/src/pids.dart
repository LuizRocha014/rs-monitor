import 'hex.dart';

typedef PidDecoder = double Function(List<int> bytes);

int _ab(List<int> b) => (b[0] << 8) + b[1];
double _rpm(List<int> b) => _ab(b) / 4;
double _plain(List<int> b) => b[0].toDouble();
double _percent(List<int> b) => b[0] * 100 / 255;
double _temperature(List<int> b) => b[0] - 40.0;
double _timing(List<int> b) => b[0] / 2 - 64;
double _voltage(List<int> b) => _ab(b) / 1000;
double _trim(List<int> b) => b[0] * 100 / 128 - 100;
double _times3(List<int> b) => b[0] * 3.0;
double _maf(List<int> b) => _ab(b) / 100;
double _o2Voltage(List<int> b) => b[0] / 200;
double _word(List<int> b) => _ab(b).toDouble();
double _railGauge(List<int> b) => _ab(b) * 10.0;
double _catalyst(List<int> b) => _ab(b) / 10 - 40;
double _absoluteLoad(List<int> b) => _ab(b) * 100 / 255;
double _lambda(List<int> b) => _ab(b) * 2 / 65536;
double _fuelRate(List<int> b) => _ab(b) / 20;

/// Grupos da lista de sensores (tela de escolha do Painel).
abstract final class PidGroup {
  static const engine = 'Motor';
  static const air = 'Ar e admissão';
  static const fuel = 'Combustível';
  static const emissions = 'Sondas e emissões';
  static const electrical = 'Elétrica';
  static const diagnostics = 'Contadores';

  static const order = [engine, air, fuel, emissions, electrical, diagnostics];
}

/// Um sensor lido pelo app: um PID do modo 01 (SAE J1979) ou um comando AT do adaptador.
class PidDef {
  const PidDef({
    required this.key,
    required this.label,
    required this.unit,
    this.pid,
    this.command,
    this.bytes = 0,
    this.decode,
    this.min = 0,
    this.max = 100,
    this.decimals = 0,
    this.priority = 0,
    this.group = PidGroup.engine,
    this.defaultHz = 1,
    this.description = '',
  }) : assert(pid != null || command != null);

  final String key;
  final String label;
  final String unit;
  final int? pid;
  final String? command;
  final int bytes;
  final PidDecoder? decode;
  final double min;
  final double max;
  final int decimals;

  /// Desempate do agendador: maior lê primeiro.
  final int priority;
  final String group;

  /// Leituras por segundo quando o sensor está no Painel.
  final double defaultHz;

  /// Uma linha explicando o que é (tela de escolha).
  final String description;

  bool get isObd => pid != null;

  /// "010C" ou "ATRV".
  String get code => isObd ? '01${hex2(pid!)}' : command!;

  @override
  String toString() => key;
}

abstract final class Pids {
  // ---- Motor
  static const rpm = PidDef(
      key: 'rpm', label: 'Rotação', unit: 'rpm', pid: 0x0C, bytes: 2, decode: _rpm, max: 8000, priority: 10,
      defaultHz: 5, description: 'Giro do motor');
  static const speed = PidDef(
      key: 'speed', label: 'Velocidade', unit: 'km/h', pid: 0x0D, bytes: 1, decode: _plain, max: 220, priority: 9,
      defaultHz: 2, description: 'Velocidade calculada pela ECU');
  static const load = PidDef(
      key: 'load', label: 'Carga', unit: '%', pid: 0x04, bytes: 1, decode: _percent, priority: 4, defaultHz: 2,
      description: 'Carga calculada do motor');
  static const absoluteLoad = PidDef(
      key: 'absoluteLoad', label: 'Carga absoluta', unit: '%', pid: 0x43, bytes: 2, decode: _absoluteLoad, max: 150,
      priority: 3, defaultHz: 2, description: 'Massa de ar por ciclo, em % do máximo');
  static const timing = PidDef(
      key: 'timing', label: 'Avanço', unit: '°', pid: 0x0E, bytes: 1, decode: _timing, min: -10, max: 45, decimals: 1,
      priority: 4, defaultHz: 2, description: 'Avanço de ignição antes do PMS');
  static const coolant = PidDef(
      key: 'coolant', label: 'Temp. motor', unit: '°C', pid: 0x05, bytes: 1, decode: _temperature, min: 40, max: 130,
      priority: 3, description: 'Temperatura do líquido de arrefecimento');
  static const oilTemp = PidDef(
      key: 'oilTemp', label: 'Temp. óleo', unit: '°C', pid: 0x5C, bytes: 1, decode: _temperature, min: 40, max: 150,
      priority: 3, description: 'Temperatura do óleo do motor');
  static const runTime = PidDef(
      key: 'runTime', label: 'Motor ligado', unit: 's', pid: 0x1F, bytes: 2, decode: _word, max: 3600,
      defaultHz: 0.5, description: 'Tempo desde a partida');

  // ---- Ar e admissão
  static const map = PidDef(
      key: 'map', label: 'MAP', unit: 'kPa', pid: 0x0B, bytes: 1, decode: _plain, min: 20, max: 105, priority: 6,
      group: PidGroup.air, defaultHz: 3, description: 'Pressão absoluta do coletor de admissão');
  static const intake = PidDef(
      key: 'intake', label: 'Admissão', unit: '°C', pid: 0x0F, bytes: 1, decode: _temperature, min: 0, max: 80,
      priority: 2, group: PidGroup.air, description: 'Temperatura do ar de admissão');
  static const maf = PidDef(
      key: 'maf', label: 'Fluxo de ar (MAF)', unit: 'g/s', pid: 0x10, bytes: 2, decode: _maf, max: 200, decimals: 1,
      priority: 5, group: PidGroup.air, defaultHz: 3, description: 'Massa de ar medida pelo sensor MAF');
  static const baro = PidDef(
      key: 'baro', label: 'Pressão atmosférica', unit: 'kPa', pid: 0x33, bytes: 1, decode: _plain, min: 70, max: 105,
      group: PidGroup.air, defaultHz: 0.2, description: 'Pressão barométrica');
  static const ambient = PidDef(
      key: 'ambient', label: 'Temp. ambiente', unit: '°C', pid: 0x46, bytes: 1, decode: _temperature, min: -10, max: 50,
      group: PidGroup.air, defaultHz: 0.2, description: 'Temperatura do ar externo');
  static const throttle = PidDef(
      key: 'throttle', label: 'Borboleta', unit: '%', pid: 0x11, bytes: 1, decode: _percent, priority: 6,
      group: PidGroup.air, defaultHz: 3, description: 'Posição absoluta da borboleta');
  static const relativeThrottle = PidDef(
      key: 'relativeThrottle', label: 'Borboleta relativa', unit: '%', pid: 0x45, bytes: 1, decode: _percent,
      priority: 5, group: PidGroup.air, defaultHz: 3, description: 'Posição relativa da borboleta');
  static const throttleB = PidDef(
      key: 'throttleB', label: 'Borboleta B', unit: '%', pid: 0x47, bytes: 1, decode: _percent, priority: 4,
      group: PidGroup.air, defaultHz: 2, description: 'Segundo sensor de posição da borboleta');
  static const pedalD = PidDef(
      key: 'pedalD', label: 'Pedal do acelerador', unit: '%', pid: 0x49, bytes: 1, decode: _percent, priority: 5,
      group: PidGroup.air, defaultHz: 3, description: 'Posição do pedal (sensor D)');
  static const pedalE = PidDef(
      key: 'pedalE', label: 'Pedal do acelerador E', unit: '%', pid: 0x4A, bytes: 1, decode: _percent, priority: 4,
      group: PidGroup.air, defaultHz: 2, description: 'Posição do pedal (sensor E)');
  static const throttleActuator = PidDef(
      key: 'throttleActuator', label: 'Atuador da borboleta', unit: '%', pid: 0x4C, bytes: 1, decode: _percent,
      priority: 4, group: PidGroup.air, defaultHz: 2, description: 'Abertura comandada pela ECU');

  // ---- Combustível
  static const shortTrim = PidDef(
      key: 'shortTrim', label: 'Correção curta', unit: '%', pid: 0x06, bytes: 1, decode: _trim, min: -25, max: 25,
      decimals: 1, priority: 4, group: PidGroup.fuel, defaultHz: 2, description: 'Ajuste de combustível de curto prazo (banco 1)');
  static const longTrim = PidDef(
      key: 'longTrim', label: 'Correção longa', unit: '%', pid: 0x07, bytes: 1, decode: _trim, min: -25, max: 25,
      decimals: 1, priority: 3, group: PidGroup.fuel, defaultHz: 0.5, description: 'Ajuste de combustível de longo prazo (banco 1)');
  static const fuelPressure = PidDef(
      key: 'fuelPressure', label: 'Pressão de combustível', unit: 'kPa', pid: 0x0A, bytes: 1, decode: _times3, max: 765,
      group: PidGroup.fuel, defaultHz: 1, description: 'Pressão na linha de combustível');
  static const railPressure = PidDef(
      key: 'railPressure', label: 'Pressão no rail', unit: 'kPa', pid: 0x23, bytes: 2, decode: _railGauge, max: 30000,
      group: PidGroup.fuel, defaultHz: 1, description: 'Pressão manométrica no rail (injeção direta)');
  static const fuelLevel = PidDef(
      key: 'fuelLevel', label: 'Nível do tanque', unit: '%', pid: 0x2F, bytes: 1, decode: _percent,
      group: PidGroup.fuel, defaultHz: 0.2, description: 'Combustível no tanque');
  static const fuelRate = PidDef(
      key: 'fuelRate', label: 'Consumo instantâneo', unit: 'L/h', pid: 0x5E, bytes: 2, decode: _fuelRate, max: 40,
      decimals: 1, priority: 3, group: PidGroup.fuel, defaultHz: 1, description: 'Vazão de combustível do motor');
  static const ethanol = PidDef(
      key: 'ethanol', label: 'Etanol no tanque', unit: '%', pid: 0x52, bytes: 1, decode: _percent,
      group: PidGroup.fuel, defaultHz: 0.2, description: 'Proporção de etanol detectada (flex)');
  static const lambda = PidDef(
      key: 'lambda', label: 'Lambda comandado', unit: 'λ', pid: 0x44, bytes: 2, decode: _lambda, min: 0.7, max: 1.3,
      decimals: 2, priority: 3, group: PidGroup.fuel, defaultHz: 2, description: 'Relação ar/combustível pedida pela ECU');

  // ---- Sondas e emissões
  static const o2Upstream = PidDef(
      key: 'o2Upstream', label: 'Sonda antes do cat.', unit: 'V', pid: 0x14, bytes: 2, decode: _o2Voltage, max: 1.1,
      decimals: 2, priority: 3, group: PidGroup.emissions, defaultHz: 3, description: 'Tensão da sonda lambda (banco 1, sensor 1)');
  static const o2Downstream = PidDef(
      key: 'o2Downstream', label: 'Sonda depois do cat.', unit: 'V', pid: 0x15, bytes: 2, decode: _o2Voltage, max: 1.1,
      decimals: 2, priority: 2, group: PidGroup.emissions, defaultHz: 1, description: 'Tensão da sonda lambda (banco 1, sensor 2)');
  static const catalystTemp = PidDef(
      key: 'catalystTemp', label: 'Temp. catalisador', unit: '°C', pid: 0x3C, bytes: 2, decode: _catalyst, max: 900,
      group: PidGroup.emissions, defaultHz: 0.5, description: 'Temperatura do catalisador (banco 1, sensor 1)');
  static const egr = PidDef(
      key: 'egr', label: 'EGR comandada', unit: '%', pid: 0x2C, bytes: 1, decode: _percent,
      group: PidGroup.emissions, defaultHz: 1, description: 'Abertura comandada da recirculação de gases');
  static const purge = PidDef(
      key: 'purge', label: 'Purga do cânister', unit: '%', pid: 0x2E, bytes: 1, decode: _percent,
      group: PidGroup.emissions, defaultHz: 0.5, description: 'Purga evaporativa comandada');

  // ---- Elétrica
  static const ecuVoltage = PidDef(
      key: 'ecuVoltage', label: 'Tensão ECU', unit: 'V', pid: 0x42, bytes: 2, decode: _voltage, min: 10, max: 16,
      decimals: 1, priority: 1, group: PidGroup.electrical, defaultHz: 0.5, description: 'Tensão no módulo de controle (0142)');
  static const battery = PidDef(
      key: 'battery', label: 'Bateria', unit: 'V', command: 'ATRV', min: 10, max: 16, decimals: 1, priority: 1,
      group: PidGroup.electrical, defaultHz: 0.2, description: 'Tensão medida pelo próprio adaptador (ATRV)');

  // ---- Contadores
  static const distanceWithMil = PidDef(
      key: 'distanceWithMil', label: 'Km com luz de injeção', unit: 'km', pid: 0x21, bytes: 2, decode: _word, max: 65535,
      group: PidGroup.diagnostics, defaultHz: 0.1, description: 'Distância rodada com a luz de injeção acesa');
  static const timeWithMil = PidDef(
      key: 'timeWithMil', label: 'Tempo com luz de injeção', unit: 'min', pid: 0x4D, bytes: 2, decode: _word,
      max: 65535, group: PidGroup.diagnostics, defaultHz: 0.1, description: 'Tempo com a luz de injeção acesa');
  static const warmUps = PidDef(
      key: 'warmUps', label: 'Aquecimentos', unit: '', pid: 0x30, bytes: 1, decode: _plain, max: 255,
      group: PidGroup.diagnostics, defaultHz: 0.1, description: 'Ciclos de aquecimento desde que os códigos foram apagados');
  static const distanceSinceClear = PidDef(
      key: 'distanceSinceClear', label: 'Km desde o reset', unit: 'km', pid: 0x31, bytes: 2, decode: _word,
      max: 65535, group: PidGroup.diagnostics, defaultHz: 0.1, description: 'Distância desde que os códigos foram apagados');
  static const timeSinceClear = PidDef(
      key: 'timeSinceClear', label: 'Tempo desde o reset', unit: 'min', pid: 0x4E, bytes: 2, decode: _word,
      max: 65535, group: PidGroup.diagnostics, defaultHz: 0.1, description: 'Tempo desde que os códigos foram apagados');

  static const all = <PidDef>[
    rpm, speed, load, absoluteLoad, timing, coolant, oilTemp, runTime,
    map, intake, maf, baro, ambient, throttle, relativeThrottle, throttleB, pedalD, pedalE, throttleActuator,
    shortTrim, longTrim, fuelPressure, railPressure, fuelLevel, fuelRate, ethanol, lambda,
    o2Upstream, o2Downstream, catalystTemp, egr, purge,
    ecuVoltage, battery,
    distanceWithMil, timeWithMil, warmUps, distanceSinceClear, timeSinceClear,
  ];

  /// Os cards do Painel até a pessoa escolher outros (o design original).
  static const defaultDashboard = ['coolant', 'intake', 'map', 'throttle', 'timing', 'load'];

  static PidDef? byKey(String key) {
    for (final def in all) {
      if (def.key == key) return def;
    }
    return null;
  }

  static PidDef? byPid(int pid) {
    for (final def in all) {
      if (def.pid == pid) return def;
    }
    return null;
  }

  /// PIDs do catálogo lidos da ECU (fica de fora o ATRV, que é do adaptador).
  static Iterable<PidDef> get obd => all.where((d) => d.isObd);
}
