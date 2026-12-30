import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:obd_core/obd_core.dart';

import '../../app/providers.dart';
import '../../app/settings.dart';
import '../../platform/ble_transport.dart';
import '../../platform/bridge.g.dart';
import '../../platform/bt_classic_transport.dart';
import '../../platform/permissions.dart';
import '../../ui/fmt.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';
import '../sensors/sensor_picker_page.dart';
import '../offline_maps/regions_page.dart';
import 'raw_log_page.dart';

/// Adaptador, conexão e ajustes do veículo.
class ConnectionPage extends ConsumerStatefulWidget {
  const ConnectionPage({super.key});

  @override
  ConsumerState<ConnectionPage> createState() => _ConnectionPageState();
}

class _ConnectionPageState extends ConsumerState<ConnectionPage> {
  late final TextEditingController _host;
  late final TextEditingController _port;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Criados aqui (e não preguiçosos): o dispose não pode usar o ref.
    final settings = ref.read(settingsProvider);
    _host = TextEditingController(text: settings.wifiHost);
    _port = TextEditingController(text: '${settings.wifiPort}');
  }

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    super.dispose();
  }

  Future<void> _save(Settings s) => ref.read(settingsProvider.notifier).save(s);

  Future<void> _connect() async {
    setState(() => _busy = true);
    var settings = ref.read(settingsProvider);
    if (settings.adapter == AdapterKind.wifi) {
      settings = settings.copyWith(wifiHost: _host.text.trim(), wifiPort: int.tryParse(_port.text.trim()) ?? 35000);
      await _save(settings);
    }
    final error = await ref.read(servicesProvider).connection.connect(settings);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
  }

  Future<void> _pickBonded() async {
    final denied = await requestAdapterPermissions(AdapterKind.bluetooth);
    if (denied != null) return _snack(denied);
    List<BondedDevice> devices;
    try {
      devices = await BtClassicTransport.bondedDevices();
    } catch (e) {
      return _snack('$e'.contains('desligado') ? 'Ligue o Bluetooth.' : 'Não deu para listar os pareados: $e');
    }
    if (!mounted) return;
    final picked = await showModalBottomSheet<BondedDevice>(
      context: context,
      backgroundColor: RsColors.surface,
      builder: (c) => SafeArea(
        child: devices.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Nenhum aparelho pareado. Pareie o ELM327 nas configurações de Bluetooth do Android (PIN 1234 ou 0000).'),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final d in devices)
                    ListTile(
                      leading: Icon(_looksLikeObd(d.name) ? Icons.directions_car : Icons.bluetooth),
                      title: Text(d.name),
                      subtitle: Text(d.address),
                      onTap: () => Navigator.pop(c, d),
                    ),
                ],
              ),
      ),
    );
    if (picked != null) {
      await _save(ref.read(settingsProvider).copyWith(adapter: AdapterKind.bluetooth, btAddress: picked.address, btName: picked.name));
      await _connect();
    }
  }

  Future<void> _scanBle() async {
    final denied = await requestAdapterPermissions(AdapterKind.ble);
    if (denied != null) return _snack(denied);
    if (!mounted) return;
    final picked = await showModalBottomSheet<ScanResult>(
      context: context,
      backgroundColor: RsColors.surface,
      builder: (c) => SafeArea(
        child: StreamBuilder<List<ScanResult>>(
          stream: BleTransport.scan(),
          builder: (context, snap) {
            final results = snap.data ?? const [];
            return ListView(
              shrinkWrap: true,
              children: [
                const ListTile(leading: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)), title: Text('Procurando…')),
                for (final r in results)
                  ListTile(
                    leading: Icon(_looksLikeObd(r.device.platformName) ? Icons.directions_car : Icons.bluetooth),
                    title: Text(r.device.platformName),
                    subtitle: Text('${r.device.remoteId.str} · ${r.rssi} dBm'),
                    onTap: () => Navigator.pop(c, r),
                  ),
              ],
            );
          },
        ),
      ),
    );
    unawaited(BleTransport.stopScan());
    if (picked != null) {
      await _save(ref.read(settingsProvider).copyWith(
            adapter: AdapterKind.ble,
            bleId: picked.device.remoteId.str,
            bleName: picked.device.platformName,
          ));
      await _connect();
    }
  }

  static bool _looksLikeObd(String name) => RegExp('obd|elm|vgate|v-link|icar|vlink', caseSensitive: false).hasMatch(name);

  void _snack(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final services = ref.read(servicesProvider);
    final settings = ref.watch(settingsProvider);
    final snapshot = ref.snapshot();
    final status = snapshot.status;
    final info = status.info;
    final running = services.client.isRunning;

    return Scaffold(
      appBar: AppBar(title: const Text('CONEXÃO')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          RsBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: ConnectionChip(snapshot: snapshot)),
                    const SizedBox(width: 8),
                    if (running)
                      TextButton(onPressed: services.connection.disconnect, child: const Text('Desconectar'))
                  ],
                ),
                const SizedBox(height: 10),
                Text(status.message ?? (status.phase.isConnected ? 'Lendo a ECU' : 'Desconectado'), style: RsText.body(14, color: RsColors.text2)),
                if (info != null) ...[
                  const SizedBox(height: 10),
                  _kv('Adaptador', '${info.version} · ${info.adapter}'),
                  _kv('Protocolo', info.protocol),
                  _kv('PIDs suportados', '${info.supportedOf(Pids.obd)} de ${Pids.obd.length}'),
                  _kv('Vários PIDs por pedido', info.multiPid ? 'sim' : 'não'),
                  _kv('Sufixo de resposta (010C1)', info.countHint ? 'sim' : 'não'),
                  _kv('Tensão pelo ATRV', info.batteryAvailable ? 'sim' : 'não'),
                  _kv('Leituras por segundo', fmtNum(snapshot.totalHz, 1)),
                ],
              ],
            ),
          ),
          const SectionTitle('ADAPTADOR', padding: EdgeInsets.fromLTRB(0, 18, 0, 8)),
          SegmentPicker<AdapterKind>(
            values: AdapterKind.values,
            selected: settings.adapter,
            label: (k) => k.label,
            onChanged: (k) => _save(settings.copyWith(adapter: k)),
          ),
          const SizedBox(height: 10),
          ..._adapterDetails(settings),
          const SizedBox(height: 12),
          PrimaryButton(
            label: _busy ? 'CONECTANDO…' : (running ? 'RECONECTAR' : 'CONECTAR'),
            onPressed: _busy ? null : _connect,
          ),
          const SectionTitle('VEÍCULO', padding: EdgeInsets.fromLTRB(0, 22, 0, 4)),
          _slider(
            'Corte de giro',
            '${fmtThousands(settings.redline.toDouble())} rpm',
            settings.redline.toDouble(),
            5000,
            8000,
            30,
            (v) => _save(settings.copyWith(redline: (v / 100).round() * 100)),
          ),
          _slider(
            'Luzes de troca começam',
            '${fmtThousands(settings.shiftSpan.toDouble())} rpm antes',
            settings.shiftSpan.toDouble(),
            1000,
            3500,
            25,
            (v) => _save(settings.copyWith(shiftSpan: (v / 100).round() * 100)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Adiantar as luzes de troca'),
            subtitle: const Text('Projeta a rotação até 150 ms à frente para compensar a leitura a ~5 Hz'),
            value: settings.extrapolateShift,
            onChanged: (v) => _save(settings.copyWith(extrapolateShift: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Modo direção ao deitar o celular'),
            value: settings.autoDriveMode,
            onChanged: (v) => _save(settings.copyWith(autoDriveMode: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Conectar ao abrir'),
            subtitle: const Text('No app e no Android Auto'),
            value: settings.autoConnect,
            onChanged: (v) => _save(settings.copyWith(autoConnect: v)),
          ),
          const SizedBox(height: 8),
          Text('Cor de destaque', style: RsText.body(16)),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final (i, color) in accentOptions.indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Semantics(
                    button: true,
                    selected: i == settings.accentIndex,
                    label: 'Cor ${i + 1}',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _save(settings.copyWith(accentIndex: i)),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(color: i == settings.accentIndex ? RsColors.text : Colors.transparent, width: 3),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.tune),
            title: const Text('Sensores do Painel'),
            subtitle: Text(settings.dashboardDefs.map((d) => d.label).join(', ')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SensorPickerPage())),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.map_outlined),
            title: const Text('Regiões offline'),
            subtitle: const Text('Mapas e rotas sem internet: baixar, verificar, excluir'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RegionsPage())),
          ),
          const SectionTitle('FERRAMENTAS', padding: EdgeInsets.fromLTRB(0, 22, 0, 4)),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.terminal),
            title: const Text('Log bruto do adaptador'),
            subtitle: const Text('Tráfego AT/OBD — base para depurar o ELM327 do carro'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RawLogPage())),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.route),
            title: const Text('Simular GPS andando pela rota'),
            subtitle: const Text('Para testar o mapa sem dirigir (celular e Android Auto). Desligue para usar o GPS real.'),
            value: settings.simulateGps,
            onChanged: (v) => ref.read(settingsProvider.notifier).save(settings.copyWith(simulateGps: v)),
          ),
        ],
      ),
    );
  }

  List<Widget> _adapterDetails(Settings s) => switch (s.adapter) {
        AdapterKind.simulated => [
            Text('ELM327 falso dentro do app: um ciclo de 60 s com marcha lenta, arrancada, cruzeiro e desaceleração, '
                'e os códigos P0340 e P0171.', style: RsText.body(14, color: RsColors.muted)),
          ],
        AdapterKind.bluetooth => [
            _pickTile(s.btName ?? 'Escolher o ELM327 pareado', s.btAddress ?? 'Toque para listar os pareados e conectar', _pickBonded),
            const SizedBox(height: 6),
            Text('Primeiro pareie o adaptador nas configurações de Bluetooth do Android (PIN 1234 ou 0000), '
                'com a ignição ligada.', style: RsText.body(13, color: RsColors.muted)),
          ],
        AdapterKind.ble => [
            _pickTile(s.bleName ?? 'Procurar adaptador BLE', s.bleId ?? 'Toque para procurar e conectar (Vgate, OBDLink CX…)', _scanBle),
          ],
        AdapterKind.wifi => [
            Row(
              children: [
                Expanded(flex: 3, child: TextField(controller: _host, decoration: const InputDecoration(labelText: 'Endereço'))),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(controller: _port, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Porta')),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Adaptador Wi-Fi: 192.168.0.10:35000. Simulador no PC: rode `dart run elm_sim` e '
                '`adb reverse tcp:35000 tcp:35000`, e use 127.0.0.1.', style: RsText.body(13, color: RsColors.muted)),
          ],
      };

  Widget _pickTile(String title, String subtitle, VoidCallback onTap) => RsBox(
        padding: EdgeInsets.zero,
        radius: 12,
        child: ListTile(
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 170, child: Text(k, style: RsText.body(13, color: RsColors.muted))),
            Expanded(child: Text(v, style: RsText.body(13))),
          ],
        ),
      );

  Widget _slider(String label, String value, double current, double min, double max, int divisions, ValueChanged<double> onChanged) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Text(label, style: RsText.body(16))),
              Text(value, style: RsText.body(14, color: RsColors.text2)),
            ],
          ),
          Slider(value: current.clamp(min, max), min: min, max: max, divisions: divisions, onChanged: onChanged),
        ],
      );
}
