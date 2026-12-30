enum PerfKind {
  zeroTo100('0–100', '0–100 KM/H'),
  sixtyTo120('60–120', '60–120 KM/H'),
  quarter400m('0–400 m', '0–400 M');

  const PerfKind(this.label, this.title);

  final String label;
  final String title;
}

enum PerfState { idle, armed, running, finished, invalid }

class PerfResult {
  const PerfResult({
    required this.kind,
    required this.durationMs,
    required this.distanceM,
    required this.precisionMs,
    required this.at,
  });

  final PerfKind kind;
  final int durationMs;
  final double distanceM;

  /// Meio intervalo médio entre leituras durante a corrida.
  final int precisionMs;
  final DateTime at;
}

/// Mede 0–100, 60–120 e 0–400 m a partir das leituras de velocidade, interpolando os cruzamentos.
class PerfDetector {
  PerfDetector(this.kind);

  static const maxGapMs = 1000;
  static const maxRunMs = 60000;

  final PerfKind kind;
  PerfState _state = PerfState.idle;
  PerfResult? _result;
  String? _invalidReason;

  ({int tMs, double v})? _prev;
  double? _startMs;
  double _distanceM = 0;
  double _peak = 0;
  final _intervals = <int>[];

  // 0–100 e 400 m: primeira leitura > 0, para estimar o instante da saída com a segunda.
  ({int tMs, double v})? _firstMoving;
  int? _lastStillMs;

  PerfState get state => _state;
  PerfResult? get result => _result;
  String? get invalidReason => _invalidReason;
  double get distanceM => _distanceM;

  /// Tempo decorrido em ms, durante a corrida.
  int elapsedMs(int nowMs) => _startMs == null ? 0 : (nowMs - _startMs!).round();

  void arm() {
    _state = PerfState.armed;
    _result = null;
    _invalidReason = null;
    _prev = null;
    _startMs = null;
    _distanceM = 0;
    _peak = 0;
    _intervals.clear();
    _firstMoving = null;
    _lastStillMs = null;
  }

  void cancel() => _state = PerfState.idle;

  void feed(double speedKmh, int tMs) {
    final prev = _prev;
    _prev = (tMs: tMs, v: speedKmh);
    switch (_state) {
      case PerfState.armed:
        _whileArmed(prev, speedKmh, tMs);
      case PerfState.running:
        if (prev != null) _whileRunning(prev, speedKmh, tMs);
      case PerfState.idle || PerfState.finished || PerfState.invalid:
        break;
    }
  }

  void _whileArmed(({int tMs, double v})? prev, double v, int tMs) {
    if (kind == PerfKind.sixtyTo120) {
      if (prev != null && prev.v < 60 && v >= 60) {
        _start(prev.tMs + (60 - prev.v) / (v - prev.v) * (tMs - prev.tMs));
        _peak = v;
      }
      return;
    }
    if (v <= 0) {
      _lastStillMs = tMs;
      _firstMoving = null;
      return;
    }
    if (_lastStillMs == null) return; // Precisa ver o carro parado antes de valer.
    final first = _firstMoving;
    if (first == null) {
      _firstMoving = (tMs: tMs, v: v);
      return;
    }
    // Reta pelas duas primeiras leituras em movimento, voltando até v = 0.
    final slope = (v - first.v) / (tMs - first.tMs);
    var start = slope > 0 ? first.tMs - first.v / slope : first.tMs.toDouble();
    start = start.clamp(_lastStillMs!.toDouble(), first.tMs.toDouble());
    _start(start);
    _distanceM = _segment(0, first.v, first.tMs - start) + _segment(first.v, v, (tMs - first.tMs).toDouble());
    _intervals.add(tMs - first.tMs);
    _peak = v;
    _checkFinish(first, v, tMs);
  }

  void _whileRunning(({int tMs, double v}) prev, double v, int tMs) {
    final gap = tMs - prev.tMs;
    if (gap > maxGapMs) return _invalidate('Leituras com intervalo de ${gap} ms');
    if (tMs - _startMs! > maxRunMs) return _invalidate('Passou de 60 s');
    if (v < _peak - 3) return _invalidate('A velocidade caiu durante a medição');
    _peak = v > _peak ? v : _peak;
    _intervals.add(gap);
    final before = _distanceM;
    _distanceM += _segment(prev.v, v, gap.toDouble());
    if (kind == PerfKind.quarter400m) {
      if (_distanceM >= 400) {
        final fraction = (400 - before) / (_distanceM - before);
        _finish(prev.tMs + fraction * gap);
      }
      return;
    }
    _checkFinish(prev, v, tMs);
  }

  void _checkFinish(({int tMs, double v}) prev, double v, int tMs) {
    final target = kind == PerfKind.sixtyTo120 ? 120.0 : 100.0;
    if (kind == PerfKind.quarter400m || v < target || prev.v >= target) return;
    _finish(prev.tMs + (target - prev.v) / (v - prev.v) * (tMs - prev.tMs));
  }

  void _start(double tMs) {
    _startMs = tMs;
    _state = PerfState.running;
  }

  void _finish(double endMs) {
    final avg = _intervals.isEmpty ? 500 : _intervals.reduce((a, b) => a + b) / _intervals.length;
    _result = PerfResult(
      kind: kind,
      durationMs: (endMs - _startMs!).round(),
      distanceM: _distanceM,
      precisionMs: (avg / 2).round(),
      at: DateTime.now(),
    );
    _state = PerfState.finished;
  }

  void _invalidate(String reason) {
    _invalidReason = reason;
    _state = PerfState.invalid;
  }

  /// Distância em metros de um trecho com velocidade linear de [v0] a [v1] km/h em [dtMs].
  static double _segment(double v0, double v1, double dtMs) => (v0 + v1) / 2 / 3.6 * dtMs / 1000;
}
