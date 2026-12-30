import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../sim/elm_emulator.dart';
import '../transport.dart';

/// ELM327 falso em memória, com latência parecida com a de um clone por Bluetooth.
class SimulatedTransport implements Transport {
  SimulatedTransport({ElmEmulator? emulator, this.baseLatencyMs = 150, this.perPidLatencyMs = 20})
      : emulator = emulator ?? ElmEmulator();

  final ElmEmulator emulator;
  final int baseLatencyMs;
  final int perPidLatencyMs;

  final _controller = StreamController<Uint8List>();
  final _pending = StringBuffer();
  Future<void> _queue = Future.value();
  bool _negotiated = false;
  bool _closed = false;

  @override
  String get description => 'Simulador interno';

  @override
  Stream<Uint8List> get incoming => _controller.stream;

  @override
  Future<void> connect() => Future.delayed(const Duration(milliseconds: 300));

  @override
  Future<void> write(Uint8List bytes) async {
    for (final char in ascii.decode(bytes, allowInvalid: true).split('')) {
      if (char == '\r') {
        final command = _pending.toString();
        _pending.clear();
        _queue = _queue.then((_) => _answer(command));
      } else {
        _pending.write(char);
      }
    }
  }

  @override
  Future<void> close() async {
    _closed = true;
    if (!_controller.isClosed) await _controller.close();
  }

  Future<void> _answer(String command) async {
    await Future<void>.delayed(Duration(milliseconds: _latency(command)));
    if (_closed) return;
    _controller.add(Uint8List.fromList(ascii.encode(emulator.handle(command))));
  }

  int _latency(String command) {
    final c = command.replaceAll(' ', '').toUpperCase();
    if (c == 'ATZ') return 500;
    if (c.startsWith('AT')) return 30;
    if (!_negotiated) {
      _negotiated = true;
      return 1500; // "SEARCHING..." na primeira consulta
    }
    final pids = c.startsWith('01') ? (c.length - 2) ~/ 2 : 1;
    return baseLatencyMs + perPidLatencyMs * (pids - 1);
  }
}
