import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:obd_core/obd_core.dart';

import '../../app/providers.dart';
import '../../ui/fmt.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/smooth.dart';
import '../../ui/widgets/tachometer.dart';
import '../sensors/sensor_picker_page.dart';
import 'dashboard_values.dart';

/// Painel do celular em pé.
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key, required this.onOpenConnection});

  final VoidCallback onOpenConnection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.snapshot();
    final settings = ref.watch(settingsProvider);
    final v = DashboardValues(snapshot, ref.read(servicesProvider), settings);
    final accent = settings.accent;
    final voltage = v.voltage;

    return ColoredBox(
      color: RsColors.bg,
      child: Column(
        children: [
          Container(
            height: 60,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: RsColors.divider)),
            ),
            child: Row(
              children: [
                RsLogo(accent: accent),
                const Spacer(),
                IconButton(
                  tooltip: 'Escolher sensores do Painel',
                  icon: const Icon(Icons.tune, color: RsColors.text2),
                  onPressed: () =>
                      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SensorPickerPage())),
                ),
                Flexible(
                  flex: 4,
                  child: ConnectionChip(snapshot: snapshot, onTap: onOpenConnection),
                ),
              ],
            ),
          ),
          ConnectBanner(
            snapshot: snapshot,
            running: ref.read(servicesProvider).client.isRunning,
            onConnect: onOpenConnection,
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, page) {
                // O conta-giros fica com o que sobra, mas nunca menos que _minDialArea: com muitos sensores (ou a
                // faixa de conexão) numa tela baixa, o Painel rola em vez de encolher o mostrador até sumir.
                final rows = (settings.dashboardDefs.length / 2).ceil();
                final cards = rows == 0 ? 0.0 : rows * _cardHeight + (rows - 1) * _cardGap;
                final free = page.maxHeight - (_shiftLightsArea + _gridTop + cards + _voltageArea);
                final fits = free >= _minDialArea;
                return SingleChildScrollView(
                  physics: fits ? const NeverScrollableScrollPhysics() : const ClampingScrollPhysics(),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                        child: ShiftLights(lit: v.lit, accent: accent, height: _shiftLightsHeight),
                      ),
                      SizedBox(
                        height: fits ? free : _minDialArea,
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final size = math.min(box.maxWidth - 72, box.maxHeight - 8).clamp(160.0, 340.0);
                            return Center(
                              child: Tachometer(
                                size: size,
                                rpm: v.rpm,
                                redline: v.redline,
                                accent: accent,
                                stroke: 14 * size / 318,
                                duration: smoothDuration(v[Pids.rpm]),
                                child: Stack(
                                  children: [
                                    Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          LiveNumber(
                                            v[Pids.rpm],
                                            empty: '0',
                                            style: RsText.number(
                                              64 * size / 318,
                                              color: RsColors.textStrong,
                                              italic: true,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text('RPM', style: RsText.label(13, spacing: 3)),
                                        ],
                                      ),
                                    ),
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 4,
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        crossAxisAlignment: CrossAxisAlignment.baseline,
                                        textBaseline: TextBaseline.alphabetic,
                                        children: [
                                          LiveNumber(
                                            v[Pids.speed],
                                            style: RsText.number(44 * size / 318, color: accent),
                                          ),
                                          const SizedBox(width: 6),
                                          Text('km/h', style: RsText.label(14, spacing: 0)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, _gridTop, 16, 0),
                        child: GridView(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: _cardGap,
                            crossAxisSpacing: _cardGap,
                            mainAxisExtent: _cardHeight,
                          ),
                          children: [
                            for (final def in settings.dashboardDefs) MetricCard(status: v[def], accent: accent),
                          ],
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.fromLTRB(16, _voltageMarginTop, 16, _voltageMarginBottom),
                        height: _voltageHeight,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFF253141)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Text(
                              voltage?.def == Pids.battery ? 'BATERIA · ATRV' : 'TENSÃO ECU · 0142',
                              style: RsText.label(11),
                            ),
                            const Spacer(),
                            Text(
                              voltage == null || voltage.freshness == SensorFreshness.unsupported
                                  ? 'Não suportado pela ECU'
                                  : '${fmtSensor(voltage)} V',
                              style: RsText.body(13, color: voltage?.hasValue == true ? RsColors.text : RsColors.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// Alturas fixas do Painel: o espaço do conta-giros é a tela menos a soma delas.
const _shiftLightsHeight = 10.0;
const _shiftLightsArea = 14.0 + _shiftLightsHeight;
const _gridTop = 10.0;
const _cardHeight = 86.0;
const _cardGap = 8.0;
const _voltageHeight = 36.0;
const _voltageMarginTop = 8.0;
const _voltageMarginBottom = 12.0;
const _voltageArea = _voltageMarginTop + _voltageHeight + _voltageMarginBottom;

/// Menor área do conta-giros (mostrador de ~230 dp): abaixo disso o Painel rola.
const _minDialArea = 240.0;
