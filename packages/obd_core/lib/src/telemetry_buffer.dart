import 'dart:collection';

import 'model.dart';

typedef Sample = ({int tMs, double value});

/// Últimas leituras de cada sensor em memória, para os gráficos.
class TelemetryBuffer {
  TelemetryBuffer({this.keepMs = 10 * 60 * 1000});

  final int keepMs;
  final _series = <String, ListQueue<Sample>>{};

  void add(Reading reading) {
    final series = _series.putIfAbsent(reading.def.key, ListQueue.new)..add((tMs: reading.tMs, value: reading.value));
    final limit = reading.tMs - keepMs;
    while (series.isNotEmpty && series.first.tMs < limit) {
      series.removeFirst();
    }
  }

  List<Sample> series(String key, {required int fromMs}) =>
      (_series[key] ?? ListQueue<Sample>()).where((s) => s.tMs >= fromMs).toList();

  /// Duas últimas amostras (para extrapolar).
  List<Sample> last(String key, int count) {
    final series = _series[key];
    if (series == null || series.isEmpty) return const [];
    return series.toList().sublist(series.length - (series.length < count ? series.length : count));
  }

  void clear() => _series.clear();
}
