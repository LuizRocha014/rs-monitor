import 'dart:ui';

import 'package:obd_core/obd_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AdapterKind {
  simulated('Simulador'),
  bluetooth('Bluetooth'),
  ble('BLE'),
  wifi('Wi-Fi');

  const AdapterKind(this.label);

  final String label;
}

const accentOptions = [Color(0xFF2E8BFF), Color(0xFF00C2FF), Color(0xFF5B7CFF)];

class Settings {
  const Settings({
    this.adapter = AdapterKind.simulated,
    this.btAddress,
    this.btName,
    this.bleId,
    this.bleName,
    this.wifiHost = '192.168.0.10',
    this.wifiPort = 35000,
    this.redline = 6500,
    this.shiftSpan = 2500,
    this.accentIndex = 0,
    this.autoDriveMode = true,
    this.autoConnect = true,
    this.extrapolateShift = true,
    this.dashboardSensors = Pids.defaultDashboard,
    this.regionCatalogUrl = defaultRegionCatalogUrl,
    this.simulateGps = false,
  });

  /// Catálogo servido pelo PC (`python -m http.server` em dist/regions) e exposto ao celular por `adb reverse`.
  static const defaultRegionCatalogUrl = 'http://127.0.0.1:8766/catalog.json';

  /// Máximo de cards no Painel do celular (o Android Auto e a central mostram os 6 primeiros).
  static const maxDashboardSensors = 8;

  final AdapterKind adapter;
  final String? btAddress;
  final String? btName;
  final String? bleId;
  final String? bleName;
  final String wifiHost;
  final int wifiPort;
  final int redline;

  /// Quantos rpm antes do corte as luzes de troca começam a acender.
  final int shiftSpan;
  final int accentIndex;

  /// Celular na horizontal → Modo direção.
  final bool autoDriveMode;

  /// Conecta sozinho ao abrir o app ou o Android Auto.
  final bool autoConnect;
  final bool extrapolateShift;

  /// Chaves dos sensores dos cards, na ordem em que aparecem.
  final List<String> dashboardSensors;

  /// De onde a tela "Regiões offline" lista e baixa os pacotes.
  final String regionCatalogUrl;

  /// GPS de teste andando pela rota ativa (para ver o mapa sem dirigir).
  final bool simulateGps;

  List<PidDef> get dashboardDefs => [for (final k in dashboardSensors) ?Pids.byKey(k)];

  Color get accent => accentOptions[accentIndex.clamp(0, accentOptions.length - 1)];

  String get adapterDescription => switch (adapter) {
        AdapterKind.simulated => 'Simulador interno',
        AdapterKind.bluetooth => btName ?? btAddress ?? 'Bluetooth (escolha o adaptador)',
        AdapterKind.ble => bleName ?? bleId ?? 'BLE (escolha o adaptador)',
        AdapterKind.wifi => '$wifiHost:$wifiPort',
      };

  bool get adapterChosen => switch (adapter) {
        AdapterKind.simulated || AdapterKind.wifi => true,
        AdapterKind.bluetooth => btAddress != null,
        AdapterKind.ble => bleId != null,
      };

  Settings copyWith({
    AdapterKind? adapter,
    String? btAddress,
    String? btName,
    String? bleId,
    String? bleName,
    String? wifiHost,
    int? wifiPort,
    int? redline,
    int? shiftSpan,
    int? accentIndex,
    bool? autoDriveMode,
    bool? autoConnect,
    bool? extrapolateShift,
    List<String>? dashboardSensors,
    String? regionCatalogUrl,
    bool? simulateGps,
  }) =>
      Settings(
        dashboardSensors: dashboardSensors ?? this.dashboardSensors,
        regionCatalogUrl: regionCatalogUrl ?? this.regionCatalogUrl,
        simulateGps: simulateGps ?? this.simulateGps,
        adapter: adapter ?? this.adapter,
        btAddress: btAddress ?? this.btAddress,
        btName: btName ?? this.btName,
        bleId: bleId ?? this.bleId,
        bleName: bleName ?? this.bleName,
        wifiHost: wifiHost ?? this.wifiHost,
        wifiPort: wifiPort ?? this.wifiPort,
        redline: redline ?? this.redline,
        shiftSpan: shiftSpan ?? this.shiftSpan,
        accentIndex: accentIndex ?? this.accentIndex,
        autoDriveMode: autoDriveMode ?? this.autoDriveMode,
        autoConnect: autoConnect ?? this.autoConnect,
        extrapolateShift: extrapolateShift ?? this.extrapolateShift,
      );
}

class SettingsRepository {
  SettingsRepository(this._prefs);

  final SharedPreferences _prefs;

  Settings load() {
    const d = Settings();
    return Settings(
      adapter: AdapterKind.values.asNameMap()[_prefs.getString('adapter')] ?? d.adapter,
      btAddress: _prefs.getString('btAddress'),
      btName: _prefs.getString('btName'),
      bleId: _prefs.getString('bleId'),
      bleName: _prefs.getString('bleName'),
      wifiHost: _prefs.getString('wifiHost') ?? d.wifiHost,
      wifiPort: _prefs.getInt('wifiPort') ?? d.wifiPort,
      redline: _prefs.getInt('redline') ?? d.redline,
      shiftSpan: _prefs.getInt('shiftSpan') ?? d.shiftSpan,
      accentIndex: _prefs.getInt('accentIndex') ?? d.accentIndex,
      autoDriveMode: _prefs.getBool('autoDriveMode') ?? d.autoDriveMode,
      autoConnect: _prefs.getBool('autoConnect') ?? d.autoConnect,
      extrapolateShift: _prefs.getBool('extrapolateShift') ?? d.extrapolateShift,
      dashboardSensors: (_prefs.getStringList('dashboardSensors') ?? d.dashboardSensors)
          .where((k) => Pids.byKey(k) != null)
          .toList(),
      regionCatalogUrl: _prefs.getString('regionCatalogUrl') ?? d.regionCatalogUrl,
      simulateGps: _prefs.getBool('simulateGps') ?? d.simulateGps,
    );
  }

  Future<void> save(Settings s) async {
    await _prefs.setString('adapter', s.adapter.name);
    await _setOrRemove('btAddress', s.btAddress);
    await _setOrRemove('btName', s.btName);
    await _setOrRemove('bleId', s.bleId);
    await _setOrRemove('bleName', s.bleName);
    await _prefs.setString('wifiHost', s.wifiHost);
    await _prefs.setInt('wifiPort', s.wifiPort);
    await _prefs.setInt('redline', s.redline);
    await _prefs.setInt('shiftSpan', s.shiftSpan);
    await _prefs.setInt('accentIndex', s.accentIndex);
    await _prefs.setBool('autoDriveMode', s.autoDriveMode);
    await _prefs.setBool('autoConnect', s.autoConnect);
    await _prefs.setBool('extrapolateShift', s.extrapolateShift);
    await _prefs.setStringList('dashboardSensors', s.dashboardSensors);
    await _prefs.setString('regionCatalogUrl', s.regionCatalogUrl);
    await _prefs.setBool('simulateGps', s.simulateGps);
  }

  Future<void> _setOrRemove(String key, String? value) =>
      value == null ? _prefs.remove(key) : _prefs.setString(key, value);
}
