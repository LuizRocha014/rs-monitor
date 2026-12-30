import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../transport.dart';

/// Adaptador Wi-Fi (normalmente 192.168.0.10:35000) ou o simulador `tools/elm_sim`.
class WifiTransport implements Transport {
  WifiTransport(this.host, this.port);

  final String host;
  final int port;

  final _controller = StreamController<Uint8List>();
  Socket? _socket;

  @override
  String get description => 'Wi-Fi $host:$port';

  @override
  Stream<Uint8List> get incoming => _controller.stream;

  @override
  Future<void> connect() async {
    final socket = await Socket.connect(host, port, timeout: const Duration(seconds: 6));
    socket.setOption(SocketOption.tcpNoDelay, true);
    socket.listen(
      _controller.add,
      onDone: _closeController,
      onError: (Object _) => _closeController(),
    );
    _socket = socket;
  }

  @override
  Future<void> write(Uint8List bytes) async {
    final socket = _socket;
    if (socket == null) throw const TransportException('Sem conexão');
    socket.add(bytes);
  }

  @override
  Future<void> close() async {
    _socket?.destroy();
    _socket = null;
    _closeController();
  }

  void _closeController() {
    if (!_controller.isClosed) _controller.close();
  }
}
