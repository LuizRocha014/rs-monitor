import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'elm_response.dart';
import 'transport.dart';

/// Conversa com o ELM327 como um terminal serial: um comando por vez, resposta até o `>`.
class ElmSession {
  ElmSession(this._transport, {this.log});

  final Transport _transport;

  /// Recebe cada linha do tráfego bruto ("> 010C", "< 410C1AF8") para o log.
  final void Function(String line)? log;

  final _buffer = StringBuffer();
  final _closed = Completer<void>();
  StreamSubscription<Uint8List>? _subscription;
  Completer<String>? _pending;
  Future<void> _queue = Future.value();
  bool _disposed = false;

  String get description => _transport.description;

  bool get isClosed => _closed.isCompleted;

  Future<void> get done => _closed.future;

  Future<void> open() async {
    await _transport.connect();
    _subscription = _transport.incoming.listen(
      _onBytes,
      onDone: _markClosed,
      onError: (Object _) => _markClosed(),
    );
  }

  /// Enfileira o comando; nunca há dois em voo.
  Future<ElmResponse> send(String command, {Duration timeout = const Duration(seconds: 2)}) {
    final run = _queue.then((_) => _send(command, timeout));
    _queue = run.then((_) {}, onError: (Object _) {});
    return run;
  }

  Future<void> close() async {
    if (_disposed) return;
    _disposed = true;
    _markClosed();
    await _subscription?.cancel();
    await _transport.close();
  }

  Future<ElmResponse> _send(String command, Duration timeout) async {
    if (isClosed) throw const TransportException('Conexão encerrada');
    _buffer.clear();
    final completer = Completer<String>();
    _pending = completer;
    log?.call('> $command');
    await _transport.write(Uint8List.fromList(ascii.encode('$command\r')));
    try {
      final raw = await Future.any<String>([
        completer.future,
        _closed.future.then<String>((_) => throw const TransportException('Conexão encerrada')),
      ]).timeout(timeout);
      return ElmResponse.parse(command, raw);
    } on TimeoutException {
      if (identical(_pending, completer)) _pending = null;
      log?.call('! timeout em $command');
      return ElmResponse.timeout(command);
    }
  }

  void _onBytes(Uint8List bytes) {
    for (final byte in bytes) {
      // Alguns clones mandam bytes nulos entre as respostas.
      if (byte == 0) continue;
      if (byte == 0x3E) {
        final text = _buffer.toString();
        _buffer.clear();
        log?.call('< ${text.replaceAll('\r', r'\r').replaceAll('\n', '')}');
        final pending = _pending;
        _pending = null;
        if (pending != null && !pending.isCompleted) pending.complete(text);
      } else {
        _buffer.writeCharCode(byte);
      }
    }
  }

  void _markClosed() {
    if (!_closed.isCompleted) _closed.complete();
  }
}
