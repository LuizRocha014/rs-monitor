import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:obd_core/obd_core.dart';

/// Adaptadores ELM327 BLE (Vgate, OBDLink CX, clones "BLE 4.0"). O serviço serial muda por
/// fabricante; tenta os conhecidos e, se não achar, o primeiro par notificar/escrever.
class BleTransport implements Transport {
  BleTransport(this.remoteId, {this.name});

  static const _knownPairs = [
    ('ffe1', 'ffe1'), // HM-10 e a maioria dos clones
    ('fff1', 'fff2'),
    ('ae02', 'ae01'),
  ];

  final String remoteId;
  final String? name;
  final _controller = StreamController<Uint8List>();
  BluetoothDevice? _device;
  BluetoothCharacteristic? _writer;
  final _subscriptions = <StreamSubscription<dynamic>>[];

  /// Varre por [timeout] e devolve os aparelhos achados (com nome).
  static Stream<List<ScanResult>> scan({Duration timeout = const Duration(seconds: 8)}) {
    FlutterBluePlus.startScan(timeout: timeout);
    return FlutterBluePlus.scanResults.map((list) => list.where((r) => r.device.platformName.isNotEmpty).toList());
  }

  static Future<void> stopScan() => FlutterBluePlus.stopScan();

  @override
  String get description => 'BLE · ${name ?? remoteId}';

  @override
  Stream<Uint8List> get incoming => _controller.stream;

  @override
  Future<void> connect() async {
    final device = BluetoothDevice.fromId(remoteId);
    _device = device;
    await device.connect(timeout: const Duration(seconds: 12), mtu: null);
    final services = await device.discoverServices();
    final characteristics = [for (final s in services) ...s.characteristics];

    BluetoothCharacteristic? find(String suffix) {
      for (final c in characteristics) {
        if (c.uuid.str.toLowerCase().endsWith(suffix)) return c;
      }
      return null;
    }

    BluetoothCharacteristic? notify;
    BluetoothCharacteristic? writer;
    for (final (n, w) in _knownPairs) {
      notify = find(n);
      writer = find(w);
      if (notify != null && writer != null) break;
    }
    notify ??= characteristics.where((c) => c.properties.notify || c.properties.indicate).firstOrNull;
    writer ??= characteristics.where((c) => c.properties.write || c.properties.writeWithoutResponse).firstOrNull;
    if (notify == null || writer == null) {
      await device.disconnect();
      throw const TransportException('Não achei o serviço serial do adaptador BLE');
    }

    _writer = writer;
    _subscriptions.add(notify.onValueReceived.listen((value) => _controller.add(Uint8List.fromList(value))));
    await notify.setNotifyValue(true);
    _subscriptions.add(device.connectionState.listen((state) {
      if (state == BluetoothConnectionState.disconnected) _closeController();
    }));
  }

  @override
  Future<void> write(Uint8List bytes) async {
    final writer = _writer;
    if (writer == null) throw const TransportException('Sem conexão BLE');
    await writer.write(bytes, withoutResponse: writer.properties.writeWithoutResponse && !writer.properties.write);
  }

  @override
  Future<void> close() async {
    for (final s in _subscriptions) {
      await s.cancel();
    }
    _subscriptions.clear();
    await _device?.disconnect();
    _closeController();
  }

  void _closeController() {
    if (!_controller.isClosed) _controller.close();
  }
}
