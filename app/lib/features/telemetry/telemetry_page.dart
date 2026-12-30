import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:obd_core/obd_core.dart';

import '../../app/providers.dart';
import '../../ui/fmt.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/line_chart.dart';
import '../../ui/widgets/page_header.dart';
import 'sessions_page.dart';

enum _Window {
  s30('30 s', 30000),
  m2('2 min', 120000),
  session('Sessão', 0);

  const _Window(this.label, this.ms);

  final String label;
  final int ms;
}

class TelemetryPage extends ConsumerStatefulWidget {
  const TelemetryPage({super.key, required this.onOpenConnection});

  final VoidCallback onOpenConnection;

  @override
  ConsumerState<TelemetryPage> createState() => _TelemetryPageState();
}

class _TelemetryPageState extends ConsumerState<TelemetryPage> {
  _Window _window = _Window.s30;

  @override
  Widget build(BuildContext context) {
    final services = ref.read(servicesProvider);
    final snapshot = ref.snapshot();
    final settings = ref.watch(settingsProvider);
    final recording = ref.watch(recordingProvider).value ?? services.recorder.state;
    final accent = settings.accent;
    final now = snapshot.tMs;
    final from = switch (_window) {
      _Window.session => services.recorder.startClockMs ?? (now - services.buffer.keepMs),
      final w => now - w.ms,
    };
    final rpm = services.buffer.series(Pids.rpm.key, fromMs: from);
    final map = services.buffer.series(Pids.map.key, fromMs: from);
    final tps = services.buffer.series(Pids.throttle.key, fromMs: from);

    return ColoredBox(
      color: RsColors.bg,
      child: Column(
        children: [
          PageHeader(
            title: 'TELEMETRIA',
            trailing: _RecButton(
              active: recording.active,
              elapsed: recording.startedAt == null ? null : DateTime.now().difference(recording.startedAt!),
              onTap: services.recorder.toggle,
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              children: [
                SegmentPicker<_Window>(
                  values: _Window.values,
                  selected: _window,
                  label: (w) => w.label,
                  onChanged: (w) => setState(() => _window = w),
                ),
                const SizedBox(height: 12),
                RsBox(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text('RPM', style: RsText.label(12))),
                          Text(fmtSensor(snapshot[Pids.rpm.key], empty: '—'), style: RsText.number(22)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      LineChart(
                        semanticsLabel: 'Gráfico de rotação',
                        fromMs: from,
                        toMs: now,
                        threshold: settings.redline / 8000,
                        series: [ChartSeries(samples: rpm, color: accent, min: 0, max: 8000)],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                RsBox(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text('MAP × BORBOLETA', style: RsText.label(12))),
                          _Legend(color: accent, label: 'MAP kPa'),
                          const SizedBox(width: 12),
                          const _Legend(color: RsColors.warn, label: 'Borb. %', dashed: true),
                        ],
                      ),
                      const SizedBox(height: 8),
                      LineChart(
                        semanticsLabel: 'Gráfico de MAP e posição da borboleta',
                        height: 96,
                        gridLines: 2,
                        fromMs: from,
                        toMs: now,
                        series: [
                          ChartSeries(samples: map, color: accent, min: 20, max: 105),
                          ChartSeries(samples: tps, color: RsColors.warn, min: 0, max: 100, dashed: true, width: 2),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                RsBox(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('TAXA DE LEITURA', style: RsText.label(12)),
                      const SizedBox(height: 8),
                      _RateRow(cells: const ['SENSOR', 'ALVO', 'REAL', 'ÚLTIMA'], header: true),
                      for (final def in {Pids.rpm, Pids.speed, Pids.map, Pids.throttle, ...settings.dashboardDefs})
                        _rateRow(snapshot[def.key]),
                      const SizedBox(height: 8),
                      Text(
                        'Total ${fmtNum(snapshot.totalHz, 1)} leituras/s'
                        '${snapshot.status.info?.multiPid == true ? ' · multi-PID ligado' : ''}',
                        style: RsText.body(12, color: RsColors.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SessionsPage())),
                  icon: const Icon(Icons.folder_open_outlined),
                  label: const Text('Sessões gravadas'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    side: const BorderSide(color: RsColors.chipBorder),
                    foregroundColor: RsColors.text2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rateRow(SensorStatus? s) {
    if (s == null) return const SizedBox.shrink();
    final unsupported = s.freshness == SensorFreshness.unsupported;
    final belowTarget = s.targetHz > 0 && s.realHz < s.targetHz * .7;
    final stale = s.freshness == SensorFreshness.stale;
    return _RateRow(
      cells: [
        s.def.label,
        s.targetHz > 0 ? fmtNum(s.targetHz, 1) : '—',
        unsupported ? 'n/s' : fmtNum(s.realHz, 1),
        s.ageMs == null ? '—' : '${fmtSeconds(s.ageMs!)} s',
      ],
      colors: [
        RsColors.text,
        RsColors.muted,
        unsupported ? RsColors.muted : (belowTarget ? RsColors.warn : RsColors.ok),
        stale ? RsColors.warn : RsColors.muted,
      ],
    );
  }
}

class _RateRow extends StatelessWidget {
  const _RateRow({required this.cells, this.colors, this.header = false});

  final List<String> cells;
  final List<Color>? colors;
  final bool header;

  @override
  Widget build(BuildContext context) => Container(
        height: header ? 28 : 34,
        decoration: header ? null : const BoxDecoration(border: Border(top: BorderSide(color: RsColors.divider))),
        child: Row(
          children: [
            for (var i = 0; i < cells.length; i++)
              Expanded(
                flex: i == 0 ? 3 : 2,
                child: Text(
                  cells[i],
                  textAlign: i == 0 ? TextAlign.left : TextAlign.right,
                  style: header
                      ? RsText.label(10, spacing: 1)
                      : (i == 0 ? RsText.body(14, color: colors![i]) : RsText.number(16, color: colors![i], weight: FontWeight.w600)),
                ),
              ),
          ],
        ),
      );
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, this.dashed = false});

  final Color color;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: dashed ? 8 : 14, height: 3, color: color),
          if (dashed) ...[const SizedBox(width: 2), Container(width: 4, height: 3, color: color)],
          const SizedBox(width: 6),
          Text(label, style: RsText.body(12, color: RsColors.muted)),
        ],
      );
}

class _RecButton extends StatelessWidget {
  const _RecButton({required this.active, required this.elapsed, required this.onTap});

  final bool active;
  final Duration? elapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 40,
        child: OutlinedButton.icon(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            backgroundColor: active ? RsColors.dangerBg : RsColors.surface,
            foregroundColor: active ? RsColors.dangerText : RsColors.text2,
            side: BorderSide(color: active ? RsColors.dangerBorder : RsColors.chipBorder),
            shape: const StadiumBorder(),
            textStyle: RsText.label(13, spacing: 1),
          ),
          icon: Icon(Icons.circle, size: 10, color: active ? RsColors.danger : RsColors.muted),
          label: Text(active ? 'GRAVANDO ${fmtClock(elapsed ?? Duration.zero)}' : 'GRAVAR'),
        ),
      );
}
