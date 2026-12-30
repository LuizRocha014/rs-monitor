import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:obd_core/obd_core.dart';

import '../ui/fmt.dart';
import 'bridge.g.dart';

/// Serviço em primeiro plano + texto da notificação ("ELM327 · 4,8 Hz").
class ForegroundNotice {
  ForegroundNotice(this.client);

  final ObdClient client;
  final _host = ServiceHostApi();
  Timer? _timer;
  String? _lastText;

  Future<void> start() async {
    try {
      await _host.start(ServiceNotice(title: 'RS Monitor', text: 'Conectando…'));
    } catch (e) {
      // Sem o serviço o app funciona com a tela aberta; só não segura a conexão em segundo plano.
      debugPrint('serviço em primeiro plano não iniciou: $e');
    }
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _update());
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    _lastText = null;
    try {
      await _host.stop();
    } catch (_) {}
  }

  Future<void> _update() async {
    final snap = client.snapshot;
    final text = snap.status.phase.isConnected
        ? 'ELM327 · ${fmtNum(snap.totalHz, 1)} Hz'
        : snap.status.message ?? 'Desconectado';
    if (text == _lastText) return;
    _lastText = text;
    try {
      await _host.update(ServiceNotice(title: 'RS Monitor', text: text));
    } catch (_) {}
  }
}
