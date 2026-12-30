import 'dart:math' as math;

import '../hex.dart';
import 'drive_profile.dart';

/// Responde como um ELM327 v1.5 ligado num Sandero RS (CAN 11/500): comandos AT,
/// modo 01 com vários PIDs, ISO-TP em respostas longas e os modos de falha.
class ElmEmulator {
  ElmEmulator({
    DriveProfile? profile,
    Stopwatch? clock,
    Set<int>? supportedPids,
    this.confirmed = const ['P0340'],
    this.pending = const ['P0171'],
    this.ignitionOn = true,
  })  : profile = profile ?? DriveProfile(),
        supportedPids = supportedPids ??
            {0x01, 0x04, 0x05, 0x06, 0x07, 0x0B, 0x0C, 0x0D, 0x0E, 0x0F, 0x11, 0x14, 0x1F, 0x2F, 0x33, 0x46, 0x52},
        _clock = clock ?? (Stopwatch()..start());

  final DriveProfile profile;
  final Set<int> supportedPids;
  List<String> confirmed;
  List<String> pending;
  bool ignitionOn;

  final Stopwatch _clock;
  bool _echo = true;
  bool _spaces = true;
  bool _linefeeds = true;

  /// Saída completa para [command], com eco, linhas e o prompt `>`.
  String handle(String command) {
    final normalized = command.replaceAll(' ', '').toUpperCase();
    final lines = _respond(normalized);
    final separator = _linefeeds ? '\r\n' : '\r';
    final echo = _echo ? '$command$separator' : '';
    return '$echo${lines.join(separator)}$separator$separator>';
  }

  List<String> _respond(String cmd) {
    if (cmd.isEmpty) return const [];
    if (cmd.startsWith('AT')) return [_at(cmd.substring(2))];
    if (!isHex(cmd) || cmd.length < 2) return const ['?'];
    if (!ignitionOn) return const ['SEARCHING...', 'UNABLE TO CONNECT'];

    final mode = cmd.substring(0, 2);
    switch (mode) {
      case '01':
        var pids = cmd.substring(2);
        if (pids.length.isOdd) pids = pids.substring(0, pids.length - 1); // sufixo de nº de respostas
        final payload = <int>[0x41];
        for (var i = 0; i + 1 < pids.length; i += 2) {
          final pid = int.parse(pids.substring(i, i + 2), radix: 16);
          final data = _pidData(pid);
          if (data != null) payload..add(pid)..addAll(data);
        }
        return payload.length == 1 ? const ['NO DATA'] : _format(payload);
      case '03':
        return _format(_dtcPayload(0x43, confirmed));
      case '07':
        return _format(_dtcPayload(0x47, pending));
      case '0A':
        return _format(_dtcPayload(0x4A, const []));
      case '04':
        confirmed = const [];
        pending = const [];
        return _format(const [0x44]);
      default:
        return const ['NO DATA'];
    }
  }

  String _at(String sub) {
    switch (sub) {
      case 'Z':
        _echo = true;
        _spaces = true;
        _linefeeds = true;
        return 'ELM327 v1.5';
      case 'I':
        return 'ELM327 v1.5';
      case '@1':
        return 'OBDII to RS232 Interpreter';
      case 'E0' || 'E1':
        _echo = sub == 'E1';
        return 'OK';
      case 'S0' || 'S1':
        _spaces = sub == 'S1';
        return 'OK';
      case 'L0' || 'L1':
        _linefeeds = sub == 'L1';
        return 'OK';
      case 'DP':
        return 'AUTO, ISO 15765-4 (CAN 11/500)';
      case 'DPN':
        return 'A6';
      case 'RV':
        return '${_values.battery.toStringAsFixed(1)}V';
    }
    if (RegExp(r'^(H[01]|SP[0-9A-C]|AT[0-2]|ST[0-9A-F]{2}|D|CAF[01]|M[01])$').hasMatch(sub)) return 'OK';
    return '?';
  }

  SimValues get _values => profile.at(_clock.elapsedMilliseconds / 1000);

  List<int>? _pidData(int pid) {
    if (pid == 0x00 || pid == 0x20 || pid == 0x40) return _supportMask(pid);
    if (!supportedPids.contains(pid)) return null;
    final v = _values;
    final seconds = _clock.elapsedMilliseconds / 1000;
    int byte(double x) => x.round().clamp(0, 255);
    switch (pid) {
      case 0x01:
        return [(confirmed.isNotEmpty ? 0x80 : 0) | confirmed.length, 0x07, 0xE5, 0x00];
      case 0x04:
        return [byte(v.load * 255 / 100)];
      case 0x05:
        return [byte(v.coolant + 40)];
      case 0x0B:
        return [byte(v.map)];
      case 0x0C:
        final raw = (v.rpm * 4).round().clamp(0, 0xFFFF);
        return [raw >> 8, raw & 0xFF];
      case 0x0D:
        return [byte(v.speed)];
      case 0x0E:
        return [byte((v.timing + 64) * 2)];
      case 0x0F:
        return [byte(v.intake + 40)];
      case 0x11:
        return [byte(v.throttle * 255 / 100)];
      case 0x42:
        final raw = (v.battery * 1000).round();
        return [raw >> 8, raw & 0xFF];
      case 0x06: // correção curta oscilando ±3 %
        return [byte((math.sin(seconds * 2) * 3 + 100) * 128 / 100)];
      case 0x07:
        return [byte((2.3 + 100) * 128 / 100)];
      case 0x14: // sonda antes do catalisador: 0,1–0,85 V
        return [byte((0.47 + 0.37 * math.sin(seconds * 6)) * 200), 0xFF];
      case 0x1F:
        final run = seconds.round().clamp(0, 0xFFFF);
        return [run >> 8, run & 0xFF];
      case 0x2F:
        return [byte(62 * 255 / 100)];
      case 0x33:
        return [95];
      case 0x46:
        return [28 + 40];
      case 0x52:
        return [byte(27 * 255 / 100)];
    }
    return null;
  }

  /// Máscara de PIDs suportados de [base]+1 a [base]+32. O bit do próximo bloco acende se houver PID além.
  List<int>? _supportMask(int base) {
    if (base > 0 && !supportedPids.any((p) => p > base && p <= base + 32)) return null;
    var mask = 0;
    for (final pid in supportedPids) {
      if (pid > base && pid <= base + 32) mask |= 1 << (32 - (pid - base));
    }
    if (supportedPids.any((p) => p > base + 32)) mask |= 1;
    return [(mask >> 24) & 0xFF, (mask >> 16) & 0xFF, (mask >> 8) & 0xFF, mask & 0xFF];
  }

  static List<int> _dtcPayload(int mode, List<String> codes) {
    final payload = [mode, codes.length];
    for (final code in codes) {
      payload.addAll(encodeDtc(code));
    }
    return payload;
  }

  /// "P0340" → [0x03, 0x40].
  static List<int> encodeDtc(String code) {
    final letter = 'PCBU'.indexOf(code[0]);
    final first = (letter << 6) | (int.parse(code[1]) << 4) | int.parse(code[2], radix: 16);
    return [first, int.parse(code.substring(3), radix: 16)];
  }

  /// Uma linha se couber em um quadro CAN; senão ISO-TP com cabeçalho de tamanho e linhas "0:", "1:"...
  List<String> _format(List<int> payload) {
    final sep = _spaces ? ' ' : '';
    String bytes(Iterable<int> b) => b.map(hex2).join(sep);
    if (payload.length <= 7) return [bytes(payload)];
    final lines = [payload.length.toRadixString(16).padLeft(3, '0').toUpperCase()];
    var index = 0;
    var chunk = 0;
    while (index < payload.length) {
      final size = chunk == 0 ? 6 : 7;
      final part = payload.skip(index).take(size).toList();
      while (part.length < size) {
        part.add(0x00);
      }
      lines.add('${(chunk % 16).toRadixString(16).toUpperCase()}:$sep${bytes(part)}');
      index += size;
      chunk++;
    }
    return lines;
  }
}
