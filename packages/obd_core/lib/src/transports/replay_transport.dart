import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../transport.dart';

/// Reproduz um log bruto gravado pelo app ("> CMD" seguido de "< RESPOSTA", com `\r` escrito literal).
/// Cada comando recebe a próxima resposta gravada para ele; sem gravação, responde "?".
class ReplayTransport implements Transport {
  ReplayTransport(Iterable<String> logLines, {this.latency = const Duration(milliseconds: 5)}) {
    String? command;
    for (final line in logLines) {
      if (line.startsWith('> ')) {
        command = line.substring(2).trim().toUpperCase();
      } else if (line.startsWith('< ') && command != null) {
        _answers.putIfAbsent(command, () => []).add(line.substring(2).replaceAll(r'\r', '\r'));
        command = null;
      }
    }
  }

  final Duration latency;
  final _answers = <String, List<String>>{};
  final _cursor = <String, int>{};
  final _controller = StreamController<Uint8List>();
  final _pending = StringBuffer();

  @override
  String get description => 'Reprodução de log';

  @override
  Stream<Uint8List> get incoming => _controller.stream;

  @override
  Future<void> connect() async {}

  @override
  Future<void> write(Uint8List bytes) async {
    for (final char in ascii.decode(bytes, allowInvalid: true).split('')) {
      if (char != '\r') {
        _pending.write(char);
        continue;
      }
      final command = _pending.toString().trim().toUpperCase();
      _pending.clear();
      final answers = _answers[command];
      var text = '?';
      if (answers != null && answers.isNotEmpty) {
        final index = _cursor[command] ?? 0;
        text = answers[index % answers.length];
        _cursor[command] = index + 1;
      }
      Future<void>.delayed(latency, () {
        if (!_controller.isClosed) _controller.add(Uint8List.fromList(latin1.encode('$text\r\r>')));
      });
    }
  }

  @override
  Future<void> close() async {
    if (!_controller.isClosed) await _controller.close();
  }
}
