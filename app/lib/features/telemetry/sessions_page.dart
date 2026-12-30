import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/providers.dart';
import '../../ui/fmt.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';

class SessionsPage extends ConsumerWidget {
  const SessionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.read(servicesProvider);
    final sessions = ref.watch(sessionsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('SESSÕES GRAVADAS')),
      body: sessions.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) => list.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text('Nenhuma sessão ainda. Use GRAVAR na Telemetria.',
                      textAlign: TextAlign.center, style: RsText.body(15, color: RsColors.muted)),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final item = list[i];
                  final duration = item.duration;
                  return RsBox(
                    padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(fmtDateTime(item.session.startedAt), style: RsText.body(15, weight: FontWeight.w600)),
                              Text(
                                '${duration == null ? 'gravando…' : fmtClock(duration)} · ${item.samples} leituras',
                                style: RsText.body(13, color: RsColors.muted),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Exportar CSV',
                          icon: const Icon(Icons.ios_share),
                          onPressed: item.samples == 0
                              ? null
                              : () async {
                                  final file = await services.recorder.exportCsv(item.session);
                                  await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], subject: 'RS Monitor — sessão'));
                                },
                        ),
                        IconButton(
                          tooltip: 'Apagar',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: duration == null
                              ? null
                              : () async {
                                  final ok = await showDialog<bool>(
                                    context: context,
                                    builder: (c) => AlertDialog(
                                      title: const Text('Apagar sessão?'),
                                      content: Text('${fmtDateTime(item.session.startedAt)} · ${item.samples} leituras'),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
                                        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Apagar')),
                                      ],
                                    ),
                                  );
                                  if (ok == true) await services.db.deleteSession(item.session.id);
                                },
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
