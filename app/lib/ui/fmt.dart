import 'package:obd_core/obd_core.dart';

/// 18.5 → "18,5".
String fmtNum(double value, int decimals) => value.toStringAsFixed(decimals).replaceAll('.', ',');

/// 3420 → "3.420".
String fmtThousands(double value) {
  final digits = value.round().abs().toString();
  final out = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
    out.write(digits[i]);
  }
  return out.toString();
}

String fmtSensor(SensorStatus? status, {String empty = '—'}) {
  if (status == null || !status.hasValue) return empty;
  return fmtValue(status.def, status.value!);
}

String fmtValue(PidDef def, double value) => def == Pids.rpm ? fmtThousands(value) : fmtNum(value, def.decimals);

/// 4000 → "há 4 s"; 400 → "há 0,4 s".
String fmtAge(int ms) => ms < 1000 ? 'há ${fmtNum(ms / 1000, 1)} s' : 'há ${(ms / 1000).round()} s';

String fmtSeconds(int ms) => fmtNum(ms / 1000, 1);

/// mm:ss
String fmtClock(Duration d) {
  final m = d.inMinutes.toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
}

String _two(int v) => v.toString().padLeft(2, '0');

/// "02/11 · 08:14"
String fmtDateTime(DateTime d) => '${_two(d.day)}/${_two(d.month)} · ${_two(d.hour)}:${_two(d.minute)}';

String fmtDate(DateTime d) => '${_two(d.day)}/${_two(d.month)}';

String dtcStatusLabel(DtcStatus s) => switch (s) {
      DtcStatus.confirmed => 'CONFIRMADO',
      DtcStatus.pending => 'PENDENTE',
      DtcStatus.permanent => 'PERMANENTE',
    };
