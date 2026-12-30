import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:obd_core/obd_core.dart';

import '../../app/providers.dart';
import '../../ui/fmt.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/page_header.dart';

/// Leitura de falhas (somente leitura: não apaga códigos).
class DiagnosticsPage extends ConsumerWidget {
  const DiagnosticsPage({super.key, required this.onOpenConnection});

  final VoidCallback onOpenConnection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.read(servicesProvider);
    final snapshot = ref.snapshot();
    final diag = ref.watch(diagnosticsProvider).value ?? services.diagnostics.state;
    final history = ref.watch(dtcScansProvider).value ?? const [];
    final info = snapshot.status.info;
    final connected = snapshot.status.phase.isConnected;
    final report = diag.report;

    return ColoredBox(
      color: RsColors.bg,
      child: Column(
        children: [
          PageHeader(
            title: 'DIAGNÓSTICO',
            trailing: Container(
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: RsColors.surface,
                border: Border.all(color: RsColors.chipBorder),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text('SOMENTE LEITURA', style: RsText.label(11, spacing: 1)),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 12),
              children: [
                RsBox(
                  margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 3.2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 10,
                    children: [
                      _Info('VEÍCULO', services.vehicle.name),
                      _Info('ADAPTADOR', info?.version ?? '—'),
                      _Info('PROTOCOLO', info?.protocol ?? (connected ? '…' : 'desconectado')),
                      _Info('PIDS SUPORTADOS', info == null ? '—' : '${info.supportedOf(Pids.obd)} de ${Pids.obd.length}'),
                    ],
                  ),
                ),
                _Summary(report: report, reading: diag.reading, error: diag.error),
                if (report != null && report.codes.isNotEmpty) ...[
                  const SectionTitle('CÓDIGOS ATIVOS'),
                  for (final code in report.codes)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: _CodeTile(code: code),
                    ),
                ],
                const SectionTitle('HISTÓRICO'),
                if (history.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text('Nenhuma leitura ainda.', style: RsText.body(14, color: RsColors.muted)),
                  )
                else
                  RsBox(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    padding: EdgeInsets.zero,
                    radius: 12,
                    child: Column(
                      children: [
                        for (final (i, scan) in history.take(8).indexed)
                          Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: i == 0 ? null : const BoxDecoration(border: Border(top: BorderSide(color: RsColors.divider))),
                            child: Row(
                              children: [
                                Expanded(child: Text(fmtDateTime(scan.at), style: RsText.body(14))),
                                Text(
                                  scan.count == 0 ? 'Sem falhas' : '${scan.count} ${scan.count == 1 ? 'código' : 'códigos'}',
                                  style: RsText.body(14, color: scan.count == 0 ? RsColors.ok : RsColors.muted),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: PrimaryButton(
              label: diag.reading ? 'LENDO…' : (connected ? 'LER CÓDIGOS' : 'SEM CONEXÃO'),
              onPressed: connected && !diag.reading ? services.diagnostics.read : (connected ? null : onOpenConnection),
            ),
          ),
        ],
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: RsText.label(10)),
          const SizedBox(height: 2),
          Text(value, style: RsText.body(15, weight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      );
}

class _Summary extends StatelessWidget {
  const _Summary({required this.report, required this.reading, required this.error});

  final DtcReport? report;
  final bool reading;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final String title;
    final String detail;
    var color = RsColors.surface;
    var border = RsColors.border;
    var icon = RsColors.muted;
    if (r == null) {
      title = reading ? 'Lendo…' : 'Não lidos';
      detail = error ?? 'Toque em LER CÓDIGOS com a ignição ligada';
    } else if (r.codes.isEmpty) {
      title = 'Sem falhas';
      detail = 'Lido ${_ago(r.at)}';
      icon = RsColors.ok;
    } else {
      title = '${r.codes.length} ${r.codes.length == 1 ? 'código' : 'códigos'}';
      final parts = [
        if (r.count(DtcStatus.confirmed) > 0) '${r.count(DtcStatus.confirmed)} confirmado',
        if (r.count(DtcStatus.pending) > 0) '${r.count(DtcStatus.pending)} pendente',
        if (r.count(DtcStatus.permanent) > 0) '${r.count(DtcStatus.permanent)} permanente',
      ];
      detail = '${parts.join(' · ')} · lido ${_ago(r.at)}${r.milOn == true ? ' · luz de injeção acesa' : ''}';
      color = RsColors.warnBg;
      border = const Color(0xFF4A3A10);
      icon = RsColors.warn;
    }
    return RsBox(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      padding: const EdgeInsets.all(16),
      color: color,
      borderColor: border,
      child: Row(
        children: [
          Icon(r != null && r.codes.isEmpty ? Icons.check_circle_outline : Icons.warning_amber_rounded, color: icon, size: 40),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: RsText.number(26)),
                const SizedBox(height: 2),
                Text(detail, style: RsText.body(13, color: r != null && r.codes.isNotEmpty ? const Color(0xFFD9C38A) : RsColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _ago(DateTime at) {
    final minutes = DateTime.now().difference(at).inMinutes;
    return minutes < 1 ? 'agora' : 'há $minutes min';
  }
}

class _CodeTile extends StatelessWidget {
  const _CodeTile({required this.code});

  final Dtc code;

  @override
  Widget build(BuildContext context) {
    final (bar, text) = switch (code.status) {
      DtcStatus.confirmed => (RsColors.danger, RsColors.dangerText),
      DtcStatus.pending => (RsColors.warn, RsColors.warnText),
      DtcStatus.permanent => (RsColors.danger, RsColors.dangerText),
    };
    return Material(
      color: RsColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: RsColors.border)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(code.code),
            content: Text('${code.description}\n\n${_explain(code.status)}'),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Fechar'))],
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                Container(width: 6, height: 48, decoration: BoxDecoration(color: bar, borderRadius: BorderRadius.circular(3))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(code.code, style: RsText.label(17, color: RsColors.text, spacing: 1, weight: FontWeight.w600))),
                          Text(dtcStatusLabel(code.status), style: RsText.body(12, color: text)),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(code.description, style: RsText.body(14, color: RsColors.text2)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _explain(DtcStatus s) => switch (s) {
        DtcStatus.confirmed => 'Confirmado: a ECU registrou a falha e pode acender a luz de injeção.',
        DtcStatus.pending => 'Pendente: a ECU viu a falha uma vez; confirma se repetir no próximo ciclo.',
        DtcStatus.permanent => 'Permanente: só sai depois que a ECU verificar que o problema foi resolvido.',
      };
}
