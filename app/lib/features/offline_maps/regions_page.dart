import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nav_core/io.dart';

import '../../app/providers.dart';
import '../../app/settings.dart';
import '../../ui/fmt.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/page_header.dart';
import 'regions_controller.dart';

/// Regiões offline: o que o catálogo oferece, o que está no aparelho, downloads, verificação e remoção.
class RegionsPage extends ConsumerStatefulWidget {
  const RegionsPage({super.key});

  @override
  ConsumerState<RegionsPage> createState() => _RegionsPageState();
}

class _RegionsPageState extends ConsumerState<RegionsPage> {
  late final RegionsController _controller = ref.read(regionsControllerProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_controller.refresh());
  }

  Future<void> _editUrl(String current) async {
    final text = TextEditingController(text: current);
    final url = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Endereço do catálogo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: text,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(hintText: 'https://…/catalog.json'),
            ),
            const SizedBox(height: 10),
            Text(
              'HTTP só para 127.0.0.1 (PC pelo cabo, com adb reverse). Fora disso, use HTTPS: os pacotes são '
              'conferidos pelo sha256, mas o catálogo e o manifesto precisam vir de uma origem confiável.',
              style: RsText.body(12, color: RsColors.muted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, Settings.defaultRegionCatalogUrl),
            child: const Text('PADRÃO'),
          ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCELAR')),
          FilledButton(onPressed: () => Navigator.pop(context, text.text.trim()), child: const Text('SALVAR')),
        ],
      ),
    );
    text.dispose();
    if (url == null || url.isEmpty) return;
    await ref.read(settingsProvider.notifier).save(ref.read(settingsProvider).copyWith(regionCatalogUrl: url));
    await _controller.refresh();
  }

  Future<void> _confirmRemove(RegionItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Excluir ${item.name}?'),
        content: Text('Libera ${formatBytes(item.bytes)}. Sem a região, o mapa e o recálculo offline deixam de funcionar nela.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCELAR')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: RsColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('EXCLUIR'),
          ),
        ],
      ),
    );
    if (ok ?? false) await _controller.remove(item.id);
  }

  Future<void> _verify(RegionItem item) async {
    final report = await _controller.verify(item.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(report.ok ? '${item.name}: arquivos íntegros.' : '${item.name}: ${report.problem}. Baixe de novo.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(regionsViewProvider).value;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            PageHeader(
              title: 'REGIÕES OFFLINE',
              trailing: IconButton(
                tooltip: 'Atualizar lista',
                onPressed: view?.loadingCatalog ?? true ? null : () => unawaited(_controller.refresh()),
                icon: const Icon(Icons.refresh),
              ),
            ),
            Expanded(
              child: view == null
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      children: [
                        _CatalogBox(view: view, onEdit: () => _editUrl(view.catalogUrl)),
                        const SizedBox(height: 6),
                        Text('Ocupado no aparelho: ${formatBytes(view.usedBytes)}', style: RsText.body(13, color: RsColors.muted)),
                        const SectionTitle('REGIÕES', padding: EdgeInsets.fromLTRB(0, 18, 0, 8)),
                        if (view.items.isEmpty)
                          Text(
                            view.catalogError == null ? 'Nenhuma região no catálogo.' : 'Sem catálogo e sem regiões instaladas.',
                            style: RsText.body(14, color: RsColors.muted),
                          ),
                        for (final item in view.items)
                          _RegionCard(
                            item: item,
                            verifying: view.verifying.contains(item.id),
                            onInstall: () => unawaited(_controller.install(item.id)),
                            onCancel: () => _controller.cancel(item.id),
                            onVerify: () => unawaited(_verify(item)),
                            onRemove: () => unawaited(_confirmRemove(item)),
                          ),
                        const SizedBox(height: 12),
                        Text(
                          'Uma região só conta como instalada quando o mapa e a rota passam na conferência de tamanho e '
                          'sha256. Download interrompido continua de onde parou.',
                          style: RsText.body(12, color: RsColors.muted2),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CatalogBox extends StatelessWidget {
  const _CatalogBox({required this.view, required this.onEdit});

  final RegionsView view;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final error = view.catalogError;
    return RsBox(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      borderColor: error != null ? RsColors.warnBorder : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('CATÁLOGO', style: RsText.label(11)),
                const SizedBox(height: 4),
                Text(view.catalogUrl, style: RsText.body(13, color: RsColors.text2), maxLines: 2, overflow: TextOverflow.ellipsis),
                if (view.loadingCatalog) ...[
                  const SizedBox(height: 8),
                  const LinearProgressIndicator(minHeight: 2),
                ] else if (error != null) ...[
                  const SizedBox(height: 6),
                  Text('Sem acesso ao catálogo: $error', style: RsText.body(12, color: RsColors.warnText), maxLines: 3, overflow: TextOverflow.ellipsis),
                ],
              ],
            ),
          ),
          IconButton(tooltip: 'Trocar endereço do catálogo', onPressed: onEdit, icon: const Icon(Icons.edit_outlined)),
        ],
      ),
    );
  }
}

class _RegionCard extends StatelessWidget {
  const _RegionCard({
    required this.item,
    required this.verifying,
    required this.onInstall,
    required this.onCancel,
    required this.onVerify,
    required this.onRemove,
  });

  final RegionItem item;
  final bool verifying;
  final VoidCallback onInstall;
  final VoidCallback onCancel;
  final VoidCallback onVerify;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final (color, label) = switch (item.status) {
      RegionStatus.installed => (RsColors.ok, 'INSTALADA'),
      RegionStatus.updateAvailable => (accent, 'ATUALIZAÇÃO'),
      RegionStatus.downloading => (accent, 'BAIXANDO'),
      RegionStatus.notInstalled => (RsColors.muted, 'NÃO INSTALADA'),
      RegionStatus.incompatible => (RsColors.warn, 'INCOMPATÍVEL'),
      RegionStatus.corrupt => (RsColors.danger, 'CORROMPIDA'),
      RegionStatus.failed => (RsColors.danger, 'FALHOU'),
    };
    final task = item.task;
    final built = item.installedBuiltAt ?? item.remote?.builtAt;
    return RsBox(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(item.name, style: RsText.label(15, color: RsColors.text, spacing: .5))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(border: Border.all(color: color), borderRadius: BorderRadius.circular(8)),
                child: Text(label, style: RsText.label(10, color: color, spacing: 1)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [
              formatBytes(item.bytes),
              if (built != null) 'dados de ${_date(built)}',
              if (item.status == RegionStatus.updateAvailable && item.remote != null) 'nova de ${_date(item.remote!.builtAt)}',
            ].join(' · '),
            style: RsText.body(13, color: RsColors.muted),
          ),
          if (item.row?.integrityProblem case final problem?)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Verificação: $problem', style: RsText.body(13, color: RsColors.dangerText)),
            )
          else if (item.row?.verifiedAt case final at?)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Íntegra em ${_date(at)}', style: RsText.body(12, color: RsColors.muted2)),
            ),
          if (item.status == RegionStatus.incompatible)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Pacote de outra versão do motor de rotas: gere de novo com o Valhalla do app.',
                  style: RsText.body(13, color: RsColors.warnText)),
            ),
          if (task != null && task.active) ...[
            const SizedBox(height: 10),
            LinearProgressIndicator(value: task.totalBytes == 0 ? null : task.fraction, minHeight: 4),
            const SizedBox(height: 6),
            Text(_taskText(task), style: RsText.body(12, color: RsColors.text2)),
          ] else if (task?.error case final error? when error.code != RegionInstallError.cancelled) ...[
            const SizedBox(height: 6),
            Text(_errorText(error), style: RsText.body(13, color: RsColors.dangerText)),
          ],
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            children: [
              if (task != null && task.active)
                TextButton(onPressed: onCancel, child: const Text('CANCELAR'))
              else ...[
                if (item.remote != null && item.status != RegionStatus.installed && item.status != RegionStatus.incompatible)
                  TextButton(
                    onPressed: onInstall,
                    child: Text(switch (item.status) {
                      RegionStatus.updateAvailable => 'ATUALIZAR',
                      RegionStatus.corrupt || RegionStatus.failed => 'BAIXAR DE NOVO',
                      _ when task?.phase == RegionTaskPhase.cancelled => 'CONTINUAR',
                      _ => 'BAIXAR',
                    }),
                  ),
                if (item.installed)
                  TextButton(onPressed: verifying ? null : onVerify, child: Text(verifying ? 'VERIFICANDO…' : 'VERIFICAR')),
                if (item.installed || task?.phase == RegionTaskPhase.cancelled)
                  TextButton(
                    onPressed: onRemove,
                    style: TextButton.styleFrom(foregroundColor: RsColors.dangerText),
                    child: const Text('EXCLUIR'),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  static String _taskText(RegionTask t) => switch (t.phase) {
        RegionTaskPhase.manifest => 'Lendo o manifesto…',
        RegionTaskPhase.downloading =>
          '${t.file == 'routing.tar' ? 'Rota' : 'Mapa'}: ${formatBytes(t.receivedBytes)} de ${formatBytes(t.totalBytes)} '
              '(${fmtNum(t.fraction * 100, 0)}%)',
        RegionTaskPhase.verifying => 'Conferindo sha256 de ${t.file}…',
        RegionTaskPhase.installing => 'Instalando…',
        _ => '',
      };

  static String _errorText(RegionInstallException e) => switch (e.code) {
        RegionInstallError.network => 'Falha de rede: ${e.message}. Toque em baixar para continuar de onde parou.',
        RegionInstallError.integrity => 'Arquivo não confere: ${e.message}.',
        RegionInstallError.storage => 'Sem espaço ou sem permissão: ${e.message}.',
        RegionInstallError.incompatible || RegionInstallError.badManifest => e.message,
        RegionInstallError.cancelled => 'Cancelado.',
      };

  static String _date(DateTime d) {
    final l = d.toLocal();
    return '${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}/${l.year}';
  }
}

String formatBytes(int bytes) {
  if (bytes < 1024 * 1024) return '${fmtNum(bytes / 1024, 0)} KB';
  if (bytes < 1024 * 1024 * 1024) return '${fmtNum(bytes / (1024 * 1024), 1)} MB';
  return '${fmtNum(bytes / (1024 * 1024 * 1024), 2)} GB';
}
