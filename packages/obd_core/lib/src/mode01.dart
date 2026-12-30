import 'elm_response.dart';

/// Interpreta uma resposta do modo 01, inclusive com vários PIDs no mesmo pedido
/// ("41 0C 1A F8 0D 3C"). [lengths] diz quantos bytes de dado cada PID pedido tem.
/// Devolve só os PIDs que vieram completos.
Map<int, List<int>> parseMode01(ElmResponse response, Map<int, int> lengths) {
  final result = <int, List<int>>{};
  for (final frame in response.frames) {
    if (frame.isEmpty || frame.first != 0x41) continue;
    var i = 1;
    while (i < frame.length) {
      final pid = frame[i];
      final length = lengths[pid];
      if (length == null || i + 1 + length > frame.length) break;
      result.putIfAbsent(pid, () => frame.sublist(i + 1, i + 1 + length));
      i += 1 + length;
    }
    // Com mais de uma ECU respondendo, fica a primeira resposta de cada PID.
    if (result.length == lengths.length) break;
  }
  return result;
}

/// Lê a máscara de 4 bytes de "PIDs suportados" (0100, 0120, 0140) a partir de [base].
Set<int> parseSupportedMask(List<int> mask, int base) {
  final supported = <int>{};
  for (var byte = 0; byte < 4 && byte < mask.length; byte++) {
    for (var bit = 0; bit < 8; bit++) {
      if (mask[byte] & (0x80 >> bit) != 0) supported.add(base + byte * 8 + bit + 1);
    }
  }
  return supported;
}

/// "12.4V" → 12.4 (resposta do ATRV).
double? parseVoltage(ElmResponse response) {
  if (!response.ok) return null;
  final match = RegExp(r'(\d+(?:[.,]\d+)?)\s*V', caseSensitive: false).firstMatch(response.text);
  return match == null ? null : double.tryParse(match.group(1)!.replaceAll(',', '.'));
}
