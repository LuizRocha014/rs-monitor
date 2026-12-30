import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/providers.dart';
import '../../ui/theme.dart';

/// Tráfego com o ELM327. O arquivo exportado alimenta o `ReplayTransport` dos testes.
class RawLogPage extends ConsumerWidget {
  const RawLogPage({super.key});

  Future<void> _share(List<String> lines) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/rs-monitor-elm327.log');
    await file.writeAsString(lines.join('\n'));
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], subject: 'RS Monitor — log do ELM327'));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines = ref.watch(rawLogProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(
        title: const Text('LOG BRUTO'),
        actions: [
          IconButton(tooltip: 'Compartilhar', icon: const Icon(Icons.ios_share), onPressed: lines.isEmpty ? null : () => _share(lines)),
        ],
      ),
      body: lines.isEmpty
          ? Center(child: Text('Sem tráfego ainda. Conecte um adaptador.', style: RsText.body(15, color: RsColors.muted)))
          : ListView.builder(
              reverse: true,
              padding: const EdgeInsets.all(12),
              itemCount: lines.length,
              itemBuilder: (context, i) {
                final line = lines[lines.length - 1 - i];
                final color = line.startsWith('>')
                    ? Theme.of(context).colorScheme.primary
                    : (line.startsWith('!') ? RsColors.warn : RsColors.text2);
                return Text(line, style: TextStyle(fontFamily: 'monospace', fontSize: 12, color: color));
              },
            ),
    );
  }
}
