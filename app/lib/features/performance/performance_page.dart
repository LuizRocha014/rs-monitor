import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:obd_core/obd_core.dart';

import '../../app/providers.dart';
import '../../ui/fmt.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/page_header.dart';

class PerformancePage extends ConsumerWidget {
  const PerformancePage({super.key, required this.onOpenConnection});

  final VoidCallback onOpenConnection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.read(servicesProvider);
    final controller = services.performance;
    final view = ref.watch(perfProvider).value ?? controller.view;
    final runs = ref.watch(perfRunsProvider(view.kind)).value ?? const [];
    final snapshot = ref.snapshot();
    final accent = ref.watch(settingsProvider.select((s) => s.accent));
    final busy = view.state == PerfState.armed || view.state == PerfState.running;
    final connected = snapshot.status.phase.isConnected;

    final last = runs.isEmpty ? null : runs.first;
    final shownMs = switch (view.state) {
      PerfState.running => view.elapsedMs,
      PerfState.finished => view.result!.durationMs,
      _ => last?.durationMs,
    };
    final average = runs.length < 2 ? null : runs.skip(1).map((r) => r.durationMs).reduce((a, b) => a + b) / (runs.length - 1);
    final speedHz = snapshot[Pids.speed.key]?.realHz ?? 0;
    final precisionMs = view.result?.precisionMs ?? last?.precisionMs ?? (speedHz > 0 ? (500 / speedHz).round() : null);
    final best = runs.isEmpty ? null : runs.map((r) => r.durationMs).reduce((a, b) => a < b ? a : b);

    return ColoredBox(
      color: RsColors.bg,
      child: Column(
        children: [
          const PageHeader(title: 'PERFORMANCE'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              children: [
                SegmentPicker<PerfKind>(
                  values: PerfKind.values,
                  selected: view.kind,
                  label: (k) => k.label,
                  onChanged: busy ? null : controller.select,
                ),
                const SizedBox(height: 14),
                RsBox(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        switch (view.state) {
                          PerfState.armed => 'ARMADO · AGUARDANDO SAÍDA',
                          PerfState.running => 'MEDINDO · ${view.kind.title}',
                          _ => 'ÚLTIMA · ${view.kind.title}',
                        },
                        style: RsText.label(11, color: busy ? accent : RsColors.muted),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(shownMs == null ? '--' : fmtSeconds(shownMs), style: RsText.number(88, color: RsColors.textStrong, italic: true)),
                          const SizedBox(width: 8),
                          Text('s', style: RsText.label(22, spacing: 0)),
                          const Spacer(),
                          if (view.state == PerfState.running && view.speed != null)
                            Text('${view.speed!.round()} km/h', style: RsText.number(28, color: accent)),
                        ],
                      ),
                      if (view.state == PerfState.invalid)
                        Text('Medição descartada: ${view.reason}', style: RsText.body(14, color: RsColors.warnText))
                      else if (average != null && shownMs != null && !busy)
                        Text(
                          '${shownMs <= average ? '−' : '+'}${fmtSeconds((shownMs - average).abs().round())} s vs. média',
                          style: RsText.body(14, color: shownMs <= average ? RsColors.ok : RsColors.warnText),
                        ),
                      const SizedBox(height: 6),
                      Text(
                        precisionMs == null
                            ? 'A precisão depende da taxa de leitura da velocidade.'
                            : 'Precisão aprox. ±${fmtSeconds(precisionMs)} s — velocidade lida a ${fmtNum(speedHz, 1)} Hz',
                        style: RsText.body(12, color: RsColors.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                PrimaryButton(
                  label: switch (view.state) {
                    PerfState.armed || PerfState.running => 'CANCELAR',
                    PerfState.finished || PerfState.invalid => 'ARMAR DE NOVO',
                    PerfState.idle => connected ? 'ARMAR MEDIÇÃO' : 'SEM CONEXÃO',
                  },
                  color: busy ? RsColors.surface : null,
                  foreground: busy ? RsColors.text : null,
                  onPressed: busy ? controller.cancel : (connected ? controller.arm : onOpenConnection),
                ),
                const SizedBox(height: 8),
                Text(
                  view.kind == PerfKind.sixtyTo120
                      ? 'Começa sozinha ao passar de 60 km/h. Use só em local fechado.'
                      : 'Começa sozinha ao sair de 0 km/h. Use só em local fechado.',
                  textAlign: TextAlign.center,
                  style: RsText.body(13, color: RsColors.muted),
                ),
                SectionTitle('SESSÕES · ${view.kind.label}', padding: const EdgeInsets.fromLTRB(0, 22, 0, 8)),
                if (runs.isEmpty)
                  Text('Nenhuma medição ainda.', style: RsText.body(14, color: RsColors.muted))
                else
                  RsBox(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    radius: 12,
                    child: Column(
                      children: [
                        for (final run in runs.take(8))
                          SizedBox(
                            height: 36,
                            child: Row(
                              children: [
                                SizedBox(width: 52, child: Text(fmtDate(run.at), style: RsText.body(14, color: RsColors.text2))),
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: SizedBox(
                                      height: 8,
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: FractionallySizedBox(
                                          widthFactor: best! / run.durationMs,
                                          child: ColoredBox(color: run.durationMs == best ? accent : const Color(0xFF3A4C63)),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 56,
                                  child: Text('${fmtSeconds(run.durationMs)} s',
                                      textAlign: TextAlign.right, style: RsText.number(17, weight: FontWeight.w600)),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
