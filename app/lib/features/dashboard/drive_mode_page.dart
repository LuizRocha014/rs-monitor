import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:obd_core/obd_core.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../app/providers.dart';
import '../../ui/fmt.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/smooth.dart';
import '../../ui/widgets/tachometer.dart';
import 'dashboard_values.dart';

/// Celular deitado no suporte: números grandes, nada para tocar além de sair. Tela sempre ligada.
class DriveModePage extends ConsumerStatefulWidget {
  const DriveModePage({super.key, required this.onExit});

  final VoidCallback onExit;

  @override
  ConsumerState<DriveModePage> createState() => _DriveModePageState();
}

class _DriveModePageState extends ConsumerState<DriveModePage> {
  @override
  void initState() {
    super.initState();
    WakelockPlus.enable().catchError((Object _) {});
  }

  @override
  void dispose() {
    WakelockPlus.disable().catchError((Object _) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.snapshot();
    final settings = ref.watch(settingsProvider);
    final v = DashboardValues(snapshot, ref.read(servicesProvider), settings);
    final accent = settings.accent;

    return Scaffold(
      backgroundColor: RsColors.black,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            children: [
              SizedBox(
                height: 44,
                child: Row(
                  children: [
                    Expanded(child: ShiftLights(lit: v.lit, accent: accent, height: 14, gap: 5)),
                    const SizedBox(width: 16),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: snapshot.status.phase.isConnected ? RsColors.ok : RsColors.danger,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text('${fmtNum(snapshot.totalHz, 1)} Hz', style: RsText.label(12, spacing: 1)),
                    const SizedBox(width: 16),
                    SizedBox(
                      width: 56,
                      height: 44,
                      child: OutlinedButton(
                        onPressed: widget.onExit,
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor: RsColors.surface,
                          side: const BorderSide(color: RsColors.chipBorder),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Icon(Icons.close, color: RsColors.text2, semanticLabel: 'Sair do modo direção'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  final tach = math.min(box.maxHeight, box.maxWidth * .36);
                  final cardsWidth = math.min(236.0, box.maxWidth * .28);
                  return Row(
                    children: [
                      Tachometer(
                        size: tach,
                        rpm: v.rpm,
                        redline: v.redline,
                        accent: accent,
                        stroke: 14 * tach / 300,
                        duration: smoothDuration(v[Pids.rpm]),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              LiveNumber(v[Pids.rpm], empty: '0', style: RsText.number(60 * tach / 300, italic: true)),
                              Text('RPM', style: RsText.label(12, spacing: 3)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              LiveNumber(v[Pids.speed], style: RsText.number(150, color: RsColors.textStrong, italic: true)),
                              Text('KM/H', style: RsText.label(18, color: accent, spacing: 3)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 20),
                      SizedBox(
                        width: cardsWidth,
                        child: GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: (cardsWidth / 2 - 4) / math.min(120, box.maxHeight / 2 - 4),
                          children: [
                            for (final def in settings.dashboardDefs.take(4))
                              MetricCard(status: v[def], accent: accent, valueSize: 42, showBar: false, radius: 14, spread: true),
                          ],
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
