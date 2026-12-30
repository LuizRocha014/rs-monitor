import 'dtc_descriptions.dart';
import 'elm_response.dart';
import 'hex.dart';

enum DtcStatus { confirmed, pending, permanent }

class Dtc {
  const Dtc(this.code, this.status);

  final String code;
  final DtcStatus status;

  String get description => describeDtc(code);
}

class DtcReport {
  const DtcReport({required this.at, required this.milOn, required this.storedCount, required this.codes});

  final DateTime at;

  /// Luz de injeção acesa (0101, bit 7). Nulo se a ECU não respondeu.
  final bool? milOn;
  final int? storedCount;
  final List<Dtc> codes;

  int count(DtcStatus status) => codes.where((c) => c.status == status).length;
}

/// 2 bytes → "P0340". Os 2 bits altos dão a letra (P, C, B, U).
String decodeDtc(int a, int b) {
  const letters = ['P', 'C', 'B', 'U'];
  return '${letters[a >> 6]}${(a >> 4) & 0x03}${(a & 0x0F).toRadixString(16).toUpperCase()}${hex2(b)}';
}

/// Lê os códigos de uma resposta dos modos 03, 07 ou 0A. [responseMode] é 0x43, 0x47 ou 0x4A.
/// Em CAN vem um byte de contagem depois do modo; nos protocolos antigos vêm 3 pares por linha, completados com 0000.
List<String> parseDtcCodes(ElmResponse response, int responseMode) {
  if (!response.ok) return const [];
  final codes = <String>[];
  for (final frame in response.frames) {
    if (frame.isEmpty || frame.first != responseMode) continue;
    var payload = frame.sublist(1);
    if (payload.length.isOdd) payload = payload.sublist(1);
    for (var i = 0; i + 1 < payload.length; i += 2) {
      if (payload[i] == 0 && payload[i + 1] == 0) continue;
      final code = decodeDtc(payload[i], payload[i + 1]);
      if (!codes.contains(code)) codes.add(code);
    }
  }
  return codes;
}
