String hex2(int value) => value.toRadixString(16).padLeft(2, '0').toUpperCase();

bool isHex(String text) => text.isNotEmpty && RegExp(r'^[0-9A-Fa-f]+$').hasMatch(text);

/// Converte "410C1AF8" em [0x41, 0x0C, 0x1A, 0xF8]. Um dígito sobrando no fim é ignorado.
List<int> hexToBytes(String text) {
  final out = <int>[];
  for (var i = 0; i + 1 < text.length; i += 2) {
    out.add(int.parse(text.substring(i, i + 2), radix: 16));
  }
  return out;
}
