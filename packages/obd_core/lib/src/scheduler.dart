import 'dart:collection';
import 'dart:math' as math;

import 'model.dart';
import 'pids.dart';

/// O que cada tela precisa ler. Vários consumidores → vale o de maior prioridade (ordem do enum).
enum ReadProfile { idle, dashboard, telemetry, performance }

/// Leituras por segundo desejadas para cada sensor, por perfil (com os cards padrão do Painel).
final defaultRates = <ReadProfile, Map<String, double>>{
  ReadProfile.dashboard: dashboardRates(Pids.defaultDashboard),
  ReadProfile.telemetry: dashboardRates(Pids.defaultDashboard, telemetry: true),
  ReadProfile.performance: {'speed': 20, 'rpm': 4},
};

/// Rotação, velocidade e tensão sempre; mais os sensores escolhidos para os cards.
/// A Telemetria também lê MAP e borboleta, que são os gráficos dela.
Map<String, double> dashboardRates(Iterable<String> cardKeys, {bool telemetry = false}) {
  final rates = <String, double>{
    'rpm': Pids.rpm.defaultHz,
    'speed': Pids.speed.defaultHz,
    'ecuVoltage': Pids.ecuVoltage.defaultHz,
    'battery': Pids.battery.defaultHz,
    if (telemetry) 'map': Pids.map.defaultHz,
    if (telemetry) 'throttle': Pids.throttle.defaultHz,
  };
  for (final key in cardKeys) {
    final def = Pids.byKey(key);
    if (def != null) rates[key] = def.defaultHz;
  }
  return rates;
}

class ScheduleDecision {
  const ScheduleDecision.read(this.batch) : waitMs = 0;

  const ScheduleDecision.wait(this.waitMs) : batch = const [];

  final List<PidDef> batch;
  final int waitMs;
}

class _Entry {
  _Entry(this.def);

  final PidDef def;
  double targetHz = 0;
  int nextDueMs = 0;
  final hits = ListQueue<int>();
  int? lastMs;
  double? lastValue;
  int noDataStreak = 0;
  bool unsupported = false;
}

/// Agendador "prazo mais próximo primeiro": divide a capacidade do adaptador entre os sensores.
/// Quando a soma das taxas passa da capacidade medida, todas encolhem na mesma proporção.
class PollScheduler {
  PollScheduler({Map<ReadProfile, Map<String, double>>? rates})
      : rates = {for (final e in (rates ?? defaultRates).entries) e.key: Map.of(e.value)} {
    for (final def in Pids.all) {
      _entries[def.key] = _Entry(def);
    }
  }

  /// Troca as taxas de um perfil (ex.: a pessoa escolheu outros sensores para o Painel).
  void updateRates(ReadProfile profile, Map<String, double> table, int nowMs) {
    rates[profile] = Map.of(table);
    if (profile != _profile) return;
    for (final e in _entries.values) {
      final hz = table[e.def.key] ?? 0;
      if (hz > 0 && e.targetHz == 0) e.nextDueMs = nowMs;
      e.targetHz = hz;
    }
  }

  static const windowMs = 5000;
  static const _minHz = 0.2;

  final Map<ReadProfile, Map<String, double>> rates;
  final _entries = <String, _Entry>{};
  final _allHits = ListQueue<int>();
  ReadProfile _profile = ReadProfile.idle;
  int _profileSinceMs = 0;
  double _avgRequestMs = 200;
  double _avgBatch = 1;

  ReadProfile get profile => _profile;

  /// Respostas por segundo que o adaptador está conseguindo dar (estimativa).
  double get capacityHz => 1000 / _avgRequestMs * _avgBatch;

  void setProfile(ReadProfile profile, int nowMs) {
    if (profile == _profile) return;
    _profile = profile;
    _profileSinceMs = nowMs;
    final table = rates[profile] ?? const {};
    for (final e in _entries.values) {
      e.targetHz = table[e.def.key] ?? 0;
      e.nextDueMs = nowMs;
    }
  }

  /// Aplica o que a inicialização descobriu. Chamado a cada nova conexão.
  void applySupport(ElmInfo info) {
    for (final e in _entries.values) {
      e.noDataStreak = 0;
      e.unsupported = e.def.isObd ? !info.supportedPids.contains(e.def.pid) : !info.batteryAvailable;
    }
  }

  ScheduleDecision next(int nowMs, {int maxBatch = 1}) {
    final active = _active.toList()
      ..sort((a, b) {
        final byDue = a.nextDueMs.compareTo(b.nextDueMs);
        return byDue != 0 ? byDue : b.def.priority.compareTo(a.def.priority);
      });
    if (active.isEmpty) return const ScheduleDecision.wait(250);
    final first = active.first;
    if (first.nextDueMs > nowMs) return ScheduleDecision.wait(first.nextDueMs - nowMs);
    final batch = [first];
    if (first.def.isObd && maxBatch > 1) {
      // Multi-PID: leva junto quem vence em até meio período.
      for (final e in active.skip(1)) {
        if (batch.length >= maxBatch) break;
        if (e.def.isObd && e.nextDueMs <= nowMs + _periodMs(e) ~/ 2) batch.add(e);
      }
    }
    for (final e in batch) {
      _reschedule(e, nowMs);
    }
    return ScheduleDecision.read([for (final e in batch) e.def]);
  }

  /// Próximo prazo conta a partir do prazo anterior (mantém o ritmo); se atrasou mais de um período, recomeça de agora.
  void _reschedule(_Entry e, int nowMs) {
    final period = _periodMs(e);
    e.nextDueMs = nowMs - e.nextDueMs > period ? nowMs + period : e.nextDueMs + period;
  }

  void onRequestDone(int durationMs, int batchSize) {
    _avgRequestMs = _avgRequestMs * 0.8 + math.max(durationMs, 1) * 0.2;
    _avgBatch = _avgBatch * 0.8 + batchSize * 0.2;
  }

  /// [value] nulo = sem leitura. [noData] = a ECU respondeu NO DATA (3 seguidos → não suportado).
  void onResult(PidDef def, int nowMs, {double? value, bool noData = false}) {
    final e = _entries[def.key]!;
    if (value == null) {
      if (noData && ++e.noDataStreak >= 3) e.unsupported = true;
      return;
    }
    e
      ..noDataStreak = 0
      ..lastMs = nowMs
      ..lastValue = value
      ..hits.add(nowMs);
    _allHits.add(nowMs);
    _trim(nowMs);
  }

  double totalHz(int nowMs) {
    _trim(nowMs);
    return _allHits.length / _windowSeconds(nowMs);
  }

  Map<String, SensorStatus> statuses(int nowMs) {
    _trim(nowMs);
    final window = _windowSeconds(nowMs);
    return {
      for (final e in _entries.values)
        e.def.key: SensorStatus(
          def: e.def,
          value: e.lastValue,
          ageMs: e.lastMs == null ? null : nowMs - e.lastMs!,
          targetHz: e.targetHz,
          realHz: e.hits.length / window,
          freshness: _freshness(e, nowMs),
        ),
    };
  }

  Iterable<_Entry> get _active => _entries.values.where((e) => e.targetHz > 0 && !e.unsupported);

  double get _scale {
    final sum = _active.fold<double>(0, (s, e) => s + e.targetHz);
    if (sum == 0) return 1;
    return math.min(1, capacityHz * 0.9 / sum);
  }

  int _periodMs(_Entry e) {
    if (e.targetHz <= 0) return 1000;
    final hz = math.max(e.targetHz * _scale, math.min(e.targetHz, _minHz));
    return (1000 / hz).round();
  }

  double _windowSeconds(int nowMs) => (nowMs - _profileSinceMs).clamp(1000, windowMs) / 1000;

  SensorFreshness _freshness(_Entry e, int nowMs) {
    if (e.unsupported) return SensorFreshness.unsupported;
    final last = e.lastMs;
    if (last == null) return SensorFreshness.noData;
    final age = nowMs - last;
    if (age > 10000) return SensorFreshness.noData;
    final staleAfter = e.targetHz > 0 ? math.max(2000 / e.targetHz, 1000) : 3000;
    return age >= staleAfter ? SensorFreshness.stale : SensorFreshness.fresh;
  }

  void _trim(int nowMs) {
    final limit = nowMs - windowMs;
    while (_allHits.isNotEmpty && _allHits.first < limit) {
      _allHits.removeFirst();
    }
    for (final e in _entries.values) {
      while (e.hits.isNotEmpty && e.hits.first < limit) {
        e.hits.removeFirst();
      }
    }
  }
}
