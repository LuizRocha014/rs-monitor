import 'pids.dart';

class Reading {
  const Reading(this.def, this.value, this.tMs);

  final PidDef def;
  final double value;

  /// Relógio monotônico do cliente, em ms.
  final int tMs;
}

enum SensorFreshness {
  /// Lido dentro do esperado.
  fresh,

  /// Atrasado: passou de 2× o período-alvo sem leitura nova.
  stale,

  /// Nunca lido, ou sem leitura há mais de 10 s.
  noData,

  /// A ECU (ou o adaptador) não oferece esse dado.
  unsupported,
}

class SensorStatus {
  const SensorStatus({
    required this.def,
    required this.value,
    required this.ageMs,
    required this.targetHz,
    required this.realHz,
    required this.freshness,
  });

  final PidDef def;
  final double? value;
  final int? ageMs;
  final double targetHz;
  final double realHz;
  final SensorFreshness freshness;

  bool get hasValue => value != null && freshness != SensorFreshness.unsupported;
}

enum ConnectionPhase {
  disconnected,
  connecting,
  initializing,
  noEcu,
  ready,
  reading,
  diagnostics;

  bool get isConnected => this == ready || this == reading || this == diagnostics;
}

/// O que se descobriu do adaptador e da ECU na inicialização.
class ElmInfo {
  const ElmInfo({
    required this.adapter,
    required this.version,
    required this.protocol,
    required this.supportedPids,
    required this.multiPid,
    required this.countHint,
    required this.batteryAvailable,
  });

  final String adapter;
  final String version;
  final String protocol;
  final Set<int> supportedPids;

  /// Aceita vários PIDs no mesmo pedido (só CAN).
  final bool multiPid;

  /// Aceita o sufixo de nº de respostas ("010C1"), que evita esperar o timeout.
  final bool countHint;

  /// Responde ao ATRV.
  final bool batteryAvailable;

  int supportedOf(Iterable<PidDef> defs) => defs.where((d) => d.isObd && supportedPids.contains(d.pid)).length;
}

class ConnectionStatus {
  const ConnectionStatus(this.phase, {this.message, this.info});

  final ConnectionPhase phase;
  final String? message;
  final ElmInfo? info;
}

class VehicleSnapshot {
  const VehicleSnapshot({
    required this.tMs,
    required this.status,
    required this.sensors,
    required this.totalHz,
  });

  final int tMs;
  final ConnectionStatus status;
  final Map<String, SensorStatus> sensors;

  /// Respostas por segundo, somando todos os sensores.
  final double totalHz;

  SensorStatus? operator [](String key) => sensors[key];

  double? value(PidDef def) {
    final s = sensors[def.key];
    return s != null && s.hasValue ? s.value : null;
  }
}
