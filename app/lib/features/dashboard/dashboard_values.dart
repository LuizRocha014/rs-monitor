import 'package:obd_core/obd_core.dart';

import '../../app/services.dart';
import '../../app/settings.dart';

/// O que as três versões do painel (celular, Modo direção, central) mostram.
class DashboardValues {
  DashboardValues(this.snapshot, AppServices services, Settings settings)
      : rpm = snapshot.value(Pids.rpm) ?? 0,
        redline = settings.redline,
        lit = litSegments(
          _shiftRpm(snapshot, services, settings),
          redline: settings.redline,
          span: settings.shiftSpan,
        );

  final VehicleSnapshot snapshot;
  final double rpm;
  final int redline;
  final int lit;

  SensorStatus? operator [](PidDef def) => snapshot[def.key];

  int? get speed => snapshot.value(Pids.speed)?.round();

  /// Tensão da ECU (0142) se a ECU suporta; senão a da bateria lida pelo adaptador (ATRV).
  SensorStatus? get voltage {
    final ecu = snapshot[Pids.ecuVoltage.key];
    if (ecu != null && ecu.freshness != SensorFreshness.unsupported) return ecu;
    final battery = snapshot[Pids.battery.key];
    if (battery != null && battery.freshness != SensorFreshness.unsupported) return battery;
    return ecu;
  }

  static double _shiftRpm(VehicleSnapshot snapshot, AppServices services, Settings settings) {
    final rpm = snapshot.value(Pids.rpm) ?? 0;
    if (!settings.extrapolateShift || rpm == 0) return rpm;
    return extrapolate(services.buffer.last(Pids.rpm.key, 2), services.client.nowMs) ?? rpm;
  }
}
