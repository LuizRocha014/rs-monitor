import 'hex.dart';

enum ElmError {
  none,
  noData,
  unknownCommand,
  stopped,
  unableToConnect,
  busInit,
  canError,
  bufferFull,
  busBusy,
  timeout,
  other,
}

/// Resposta de um comando, já sem o prompt `>`.
class ElmResponse {
  const ElmResponse({
    required this.command,
    required this.raw,
    required this.lines,
    required this.error,
  });

  factory ElmResponse.timeout(String command) =>
      ElmResponse(command: command, raw: '', lines: const [], error: ElmError.timeout);

  factory ElmResponse.parse(String command, String raw) {
    final lines = raw
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .where((l) => !l.toUpperCase().startsWith('SEARCHING'))
        // Eco do comando, quando o adaptador ainda está com ATE1.
        .where((l) => l.replaceAll(' ', '').toUpperCase() != command.replaceAll(' ', '').toUpperCase())
        .toList();
    return ElmResponse(command: command, raw: raw, lines: lines, error: _detectError(lines));
  }

  final String command;
  final String raw;
  final List<String> lines;
  final ElmError error;

  bool get ok => error == ElmError.none;

  String get text => lines.join(' ');

  /// Quadros de dados em bytes. Linhas ISO-TP ("0:", "1:"...) de uma mesma mensagem viram um quadro só.
  List<List<int>> get frames {
    final frames = <List<int>>[];
    // Mensagem ISO-TP em montagem e o tamanho anunciado na linha de cabeçalho ("00E").
    List<int>? current;
    final lengths = <List<int>, int>{};

    for (final original in lines) {
      final line = original.replaceAll(' ', '').toUpperCase();
      if (RegExp(r'^[0-9A-F]{3}$').hasMatch(line)) {
        final message = <int>[];
        lengths[message] = int.parse(line, radix: 16);
        frames.add(message);
        current = message;
        continue;
      }
      final part = RegExp(r'^([0-9A-F]):([0-9A-F]*)$').firstMatch(line);
      if (part != null) {
        final message = current ?? <int>[];
        if (current == null) frames.add(message);
        current = message;
        message.addAll(hexToBytes(part.group(2)!));
        continue;
      }
      if (isHex(line)) {
        current = null;
        frames.add(hexToBytes(line));
      }
    }
    // Corta o enchimento (00/55/AA) do último quadro ISO-TP.
    lengths.forEach((message, length) {
      if (message.length > length) message.removeRange(length, message.length);
    });
    return frames;
  }

  static ElmError _detectError(List<String> lines) {
    final upper = lines.map((l) => l.toUpperCase()).toList();
    final joined = upper.join(' ');
    if (upper.contains('?')) return ElmError.unknownCommand;
    if (joined.contains('NO DATA')) return ElmError.noData;
    if (joined.contains('UNABLE TO CONNECT')) return ElmError.unableToConnect;
    if (joined.contains('BUS INIT') && joined.contains('ERROR')) return ElmError.busInit;
    if (joined.contains('STOPPED')) return ElmError.stopped;
    if (joined.contains('CAN ERROR')) return ElmError.canError;
    if (joined.contains('BUFFER FULL')) return ElmError.bufferFull;
    if (joined.contains('BUS BUSY')) return ElmError.busBusy;
    if (joined.contains('ERROR')) return ElmError.other;
    return ElmError.none;
  }

  @override
  String toString() => '$command → ${error == ElmError.none ? text : error.name}';
}
