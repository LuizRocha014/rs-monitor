import 'dart:async';

import 'bridge.g.dart';

/// Avisa quando uma Activity nova se liga ao motor Flutter único (ver `MainActivity.configureFlutterEngine`).
///
/// O motor sobrevive à tela. Ao reabrir o app, o mapa (view nativa do MapLibre) continua preso à Activity antiga e
/// fica em branco, e o geolocator para as leituras sem avisar a assinatura do Dart. Quem depende disso refaz.
class HostActivity implements HostActivityFlutterApi {
  HostActivity._();

  static final instance = HostActivity._();
  final _attached = StreamController<void>.broadcast();

  Stream<void> get attached => _attached.stream;

  /// Chamar uma vez no `main`.
  static void install() => HostActivityFlutterApi.setUp(instance);

  @override
  void onActivityAttached() => _attached.add(null);
}
