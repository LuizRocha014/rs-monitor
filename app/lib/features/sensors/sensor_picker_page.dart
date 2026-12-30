import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:obd_core/obd_core.dart';

import '../../app/providers.dart';
import '../../app/settings.dart';
import '../../ui/fmt.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';

/// Escolhe quais sensores aparecem nos cards do Painel (e em que ordem).
/// Rotação e velocidade ficam sempre no conta-giros, então não entram na lista.
class SensorPickerPage extends ConsumerWidget {
  const SensorPickerPage({super.key});

  static bool _pickable(PidDef d) => d != Pids.rpm && d != Pids.speed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final snapshot = ref.snapshot();
    final info = snapshot.status.info;
    final selected = settings.dashboardSensors;
    final full = selected.length >= Settings.maxDashboardSensors;
    final accent = settings.accent;

    void save(List<String> keys) => notifier.save(settings.copyWith(dashboardSensors: keys));

    void toggle(PidDef def) {
      final keys = List.of(selected);
      if (keys.contains(def.key)) {
        keys.remove(def.key);
      } else if (!full) {
        keys.add(def.key);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('O Painel comporta até ${Settings.maxDashboardSensors} sensores. Tire um antes.')),
        );
        return;
      }
      save(keys);
    }

    String status(PidDef def) {
      final s = snapshot[def.key];
      if (info == null) return def.isObd ? 'PID ${def.code}' : 'Comando ${def.code}';
      final supported = def.isObd ? info.supportedPids.contains(def.pid) : info.batteryAvailable;
      if (!supported) return 'Não suportado pela ECU';
      if (s != null && s.hasValue) return 'Agora: ${fmtSensor(s)} ${def.unit}';
      return 'Suportado';
    }

    bool unsupported(PidDef def) {
      if (info == null) return false;
      return def.isObd ? !info.supportedPids.contains(def.pid) : !info.batteryAvailable;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('SENSORES DO PAINEL'),
        actions: [
          TextButton(
            onPressed: () => save(List.of(Pids.defaultDashboard)),
            child: const Text('Padrão'),
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Text(
                'Rotação e velocidade ficam sempre no conta-giros. Escolha até ${Settings.maxDashboardSensors} sensores '
                'para os cards; arraste para mudar a ordem. O Android Auto e a central mostram os 6 primeiros, '
                'o Modo direção os 4 primeiros. Cada sensor a mais divide a velocidade de leitura do adaptador.',
                style: RsText.body(13, color: RsColors.muted),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SectionTitle('NO PAINEL · ${selected.length} DE ${Settings.maxDashboardSensors}'),
          ),
          SliverReorderableList(
            itemCount: selected.length,
            onReorderItem: (from, to) {
              final keys = List.of(selected);
              keys.insert(to, keys.removeAt(from));
              save(keys);
            },
            itemBuilder: (context, i) {
              final def = Pids.byKey(selected[i])!;
              return Padding(
                key: ValueKey(def.key),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Material(
                  color: RsColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: i < 6 ? accent.withValues(alpha: .5) : RsColors.border),
                  ),
                  child: ListTile(
                    leading: ReorderableDragStartListener(
                      index: i,
                      child: const Icon(Icons.drag_indicator, color: RsColors.muted, semanticLabel: 'Arrastar'),
                    ),
                    title: Text('${i + 1}. ${def.label}'),
                    subtitle: Text(status(def), style: RsText.body(12, color: unsupported(def) ? RsColors.warnText : RsColors.muted)),
                    trailing: IconButton(
                      tooltip: 'Tirar do Painel',
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () => toggle(def),
                    ),
                  ),
                ),
              );
            },
          ),
          for (final group in PidGroup.order) ...[
            SliverToBoxAdapter(child: SectionTitle(group.toUpperCase())),
            SliverList.list(
              children: [
                for (final def in Pids.all.where((d) => d.group == group && _pickable(d)))
                  CheckboxListTile(
                    value: selected.contains(def.key),
                    onChanged: (_) => toggle(def),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    controlAffinity: ListTileControlAffinity.trailing,
                    title: Text(def.unit.isEmpty ? def.label : '${def.label} (${def.unit})',
                        style: RsText.body(15, color: unsupported(def) ? RsColors.muted : RsColors.text)),
                    subtitle: Text('${def.description}\n${status(def)}',
                        style: RsText.body(12, color: unsupported(def) ? RsColors.warnText : RsColors.muted)),
                    isThreeLine: true,
                  ),
              ],
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}
