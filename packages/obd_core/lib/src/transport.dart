import 'dart:typed_data';

/// Canal de bytes com o adaptador. Uma instância por tentativa de conexão.
abstract interface class Transport {
  /// Texto curto para a tela de diagnóstico ("Bluetooth · OBDII", "Wi-Fi 192.168.0.10").
  String get description;

  Future<void> connect();

  Future<void> write(Uint8List bytes);

  /// Bytes crus vindos do adaptador. Fecha quando a conexão cai.
  Stream<Uint8List> get incoming;

  Future<void> close();
}

class TransportException implements Exception {
  const TransportException(this.message);

  final String message;

  @override
  String toString() => message;
}
