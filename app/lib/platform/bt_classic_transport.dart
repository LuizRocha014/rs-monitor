import 'dart:async';
import 'dart:typed_data';

import 'package:obd_core/obd_core.dart';

import 'bridge.g.dart';

/// ELM327 por Bluetooth Classic, pela ponte Kotlin (RFCOMM). O Kotlin só move bytes.
class BtClassicTransport implements Transport {
  BtClassicTransport(this.address, {this.name});

  static final _host = BtClassicHostApi();
  static BtClassicTransport? _active;
  static bool _registered = false;

  final String address;
  final String? name;
  final _controller = StreamController<Uint8List>();

  static Future<List<BondedDevice>> bondedDevices() => _host.bondedDevices();

  @override
  String get description => 'Bluetooth · ${name ?? address}';

  @override
  Stream<Uint8List> get incoming => _controller.stream;

  @override
  Future<void> connect() async {
    if (!_registered) {
      BtClassicFlutterApi.setUp(_Dispatcher());
      _registered = true;
    }
    _active = this;
    try {
      await _host.connect(address);
    } on Exception catch (e) {
      _active = null;
      throw TransportException(_message(e));
    }
  }

  @override
  Future<void> write(Uint8List bytes) async {
    try {
      await _host.write(bytes);
    } on Exception catch (e) {
      _closeController();
      throw TransportException(_message(e));
    }
  }

  @override
  Future<void> close() async {
    if (identical(_active, this)) {
      _active = null;
      await _host.disconnect();
    }
    _closeController();
  }

  void _closeController() {
    if (!_controller.isClosed) _controller.close();
  }

  static String _message(Exception e) {
    final text = e.toString();
    final match = RegExp(r'PlatformException\([^,]*, ([^,]*),').firstMatch(text);
    return match?.group(1) ?? text;
  }
}

class _Dispatcher implements BtClassicFlutterApi {
  @override
  void onBytes(Uint8List bytes) {
    final active = BtClassicTransport._active;
    if (active != null && !active._controller.isClosed) active._controller.add(bytes);
  }

  @override
  void onDisconnected(String? reason) {
    final active = BtClassicTransport._active;
    BtClassicTransport._active = null;
    active?._closeController();
  }
}
