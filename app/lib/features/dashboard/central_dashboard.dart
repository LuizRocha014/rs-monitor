import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:obd_core/obd_core.dart';

import '../../app/providers.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/smooth.dart';
import '../../ui/widgets/tachometer.dart';
import 'dashboard_values.dart';

/// Painel da central multimídia (1280×720): conta-giros grande + grade 2×3, alvos de toque grandes.
class CentralDashboard extends ConsumerWidget {
  const CentralDashboard({super.key, required this.onOpenConnection});

  final VoidCallback onOpenConnection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.read(servicesProvider);
    final snapshot = ref.snapshot();
    final settings = ref.watch(settingsProvider);
    final recording = ref.watch(recordingProvider).value?.active ?? false;
    final v = DashboardValues(snapshot, services, settings);
    final accent = settings.accent;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      child: Column(
        children: [
          SizedBox(
            height: 44,
            child: Row(
              children: [
                Expanded(child: ShiftLights(lit: v.lit, accent: accent, height: 16, gap: 6)),
                const SizedBox(width: 20),
                ConnectionChip(snapshot: snapshot, onTap: onOpenConnection, height: 44, fontSize: 14),
                const SizedBox(width: 12),
                SizedBox(
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: services.recorder.toggle,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: recording ? RsColors.dangerBg : RsColors.surface,
                      foregroundColor: recording ? RsColors.dangerText : RsColors.text2,
                      side: BorderSide(color: recording ? RsColors.dangerBorder : RsColors.chipBorder),
                      shape: const StadiumBorder(),
                      textStyle: RsText.label(14, spacing: 1),
                    ),
                    icon: Icon(Icons.circle, size: 10, color: recording ? RsColors.danger : RsColors.muted),
                    label: Text(recording ? 'GRAVANDO' : 'REC'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              final tach = math.min(box.maxHeight, box.maxWidth * .5);
              return Row(
                children: [
                  SizedBox(
                    width: tach + 20,
                    child: Center(
                      child: Tachometer(
                        size: tach,
                        rpm: v.rpm,
                        redline: v.redline,
                        accent: accent,
                        stroke: 22 * tach / 540,
                        duration: smoothDuration(v[Pids.rpm]),
                        child: Stack(
                          children: [
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  LiveNumber(v[Pids.speed],
                                      style: RsText.number(136 * tach / 540, color: RsColors.textStrong, italic: true)),
                                  Text('KM/H', style: RsText.label(18, color: accent, spacing: 4)),
                                ],
                              ),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 10,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  LiveNumber(v[Pids.rpm], empty: '0', style: RsText.number(44 * tach / 540)),
                                  const SizedBox(width: 8),
                                  Text('RPM', style: RsText.label(14, spacing: 2)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      children: [
                        for (final (r, row) in _rows(settings.dashboardDefs.take(6).toList()).indexed) ...[
                          if (r > 0) const SizedBox(height: 12),
                          Expanded(
                            child: Row(
                              children: [
                                for (final (c, def) in row.indexed) ...[
                                  if (c > 0) const SizedBox(width: 12),
                                  Expanded(
                                    child: def == null
                                        ? const SizedBox()
                                        : MetricCard(
                                            status: v[def],
                                            accent: accent,
                                            valueSize: 64,
                                            labelSize: 14,
                                            radius: 18,
                                            spread: true,
                                            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                                          ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  /// Pares para a grade de 2 colunas; um sensor sozinho no fim ganha um vizinho vazio.
  static List<List<PidDef?>> _rows(List<PidDef> defs) => [
        for (var i = 0; i < defs.length; i += 2) [defs[i], i + 1 < defs.length ? defs[i + 1] : null],
      ];
}
