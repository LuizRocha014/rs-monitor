import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:obd_core/obd_core.dart';

import '../../app/providers.dart';
import '../../app/services.dart';
import '../../ui/theme.dart';
import '../connection/connection_page.dart';
import '../dashboard/central_dashboard.dart';
import '../dashboard/dashboard_page.dart';
import '../dashboard/drive_mode_page.dart';
import '../diagnostics/diagnostics_page.dart';
import '../map/map_page.dart';
import '../performance/performance_page.dart';
import '../telemetry/telemetry_page.dart';

enum AppTab {
  dashboard('PAINEL', 'PAINEL', Icons.speed),
  map('MAPA', 'MAPA', Icons.map_outlined),
  telemetry('TELEMETRIA', 'TELEMETRIA', Icons.show_chart),
  diagnostics('DIAGNÓSTICO', 'FALHAS', Icons.warning_amber_rounded),
  performance('PERFORMANCE', 'PERF.', Icons.timer_outlined);

  const AppTab(this.label, this.shortLabel, this.icon);

  final String label;
  final String shortLabel;
  final IconData icon;

  ReadProfile get profile => this == telemetry ? ReadProfile.telemetry : ReadProfile.dashboard;
}

/// Escolhe o layout: central (tela larga), Modo direção (celular deitado) ou celular em pé.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> with WidgetsBindingObserver {
  AppTab _tab = AppTab.dashboard;
  bool _driveDismissed = false;
  bool _visible = true;

  late final AppServices _services = ref.read(servicesProvider);

  @override
  void initState() {
    super.initState();
    _services; // lido aqui: o dispose não pode usar o ref.
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyProfile());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    setUiProfile(_services, null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    _applyProfile();
  }

  void _applyProfile() => setUiProfile(_services, _visible ? _tab.profile : null);

  void _select(AppTab tab) {
    setState(() => _tab = tab);
    _applyProfile();
  }

  void _openConnection() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ConnectionPage()));

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final landscape = media.orientation == Orientation.landscape;
    final central = media.size.shortestSide >= 550 && media.size.width >= 900;
    final autoDrive = ref.watch(settingsProvider.select((s) => s.autoDriveMode));
    if (!landscape) _driveDismissed = false;

    if (central) {
      return _CentralShell(tab: _tab, onSelect: _select, onOpenConnection: _openConnection);
    }
    if (landscape && autoDrive && !_driveDismissed) {
      return DriveModePage(onExit: () => setState(() => _driveDismissed = true));
    }

    final accent = Theme.of(context).colorScheme.primary;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _tab.index,
          children: [
            DashboardPage(onOpenConnection: _openConnection),
            // Montado só quando visível: o mapa e o GPS desligam ao sair da aba.
            if (_tab == AppTab.map) const MapPage() else const SizedBox.shrink(),
            TelemetryPage(onOpenConnection: _openConnection),
            DiagnosticsPage(onOpenConnection: _openConnection),
            PerformancePage(onOpenConnection: _openConnection),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          height: 76,
          decoration: const BoxDecoration(
            color: RsColors.nav,
            border: Border(top: BorderSide(color: RsColors.divider)),
          ),
          child: Row(
            children: [
              for (final tab in AppTab.values)
                Expanded(child: _BottomItem(tab: tab, selected: tab == _tab, accent: accent, onTap: () => _select(tab))),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomItem extends StatelessWidget {
  const _BottomItem({required this.tab, required this.selected, required this.accent, required this.onTap});

  final AppTab tab;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? accent : RsColors.muted;
    return Semantics(
      selected: selected,
      button: true,
      label: tab.label,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: selected ? accent : Colors.transparent, width: 3))),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(tab.icon, color: color, size: 24),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(tab.label, style: RsText.label(11, color: color, spacing: .5))),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CentralShell extends StatelessWidget {
  const _CentralShell({required this.tab, required this.onSelect, required this.onOpenConnection});

  final AppTab tab;
  final ValueChanged<AppTab> onSelect;
  final VoidCallback onOpenConnection;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final Widget content = switch (tab) {
      AppTab.dashboard => CentralDashboard(onOpenConnection: onOpenConnection),
      AppTab.map => const MapPage(),
      AppTab.telemetry => TelemetryPage(onOpenConnection: onOpenConnection),
      AppTab.diagnostics => DiagnosticsPage(onOpenConnection: onOpenConnection),
      AppTab.performance => PerformancePage(onOpenConnection: onOpenConnection),
    };
    return Scaffold(
      backgroundColor: RsColors.black,
      body: Row(
        children: [
          Container(
            width: 112,
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
            decoration: const BoxDecoration(
              color: Color(0xFF070A0E),
              border: Border(right: BorderSide(color: RsColors.divider)),
            ),
            child: Column(
              children: [
                SizedBox(
                  height: 56,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('RS', style: RsText.label(22, color: RsColors.text, spacing: 1, weight: FontWeight.w600)),
                      Text('MONITOR', style: RsText.label(10, color: accent, spacing: 2)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                for (final t in AppTab.values) ...[
                  _RailItem(tab: t, selected: t == tab, accent: accent, onTap: () => onSelect(t)),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
          Expanded(
            child: tab == AppTab.dashboard || tab == AppTab.map
                ? content
                : Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: content)),
          ),
        ],
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({required this.tab, required this.selected, required this.accent, required this.onTap});

  final AppTab tab;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? accent : RsColors.muted;
    return Semantics(
      selected: selected,
      button: true,
      label: tab.label,
      child: Material(
        color: selected ? const Color(0xFF0B1A2E) : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? accent : Colors.transparent),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: SizedBox(
            height: 88,
            width: double.infinity,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(tab.icon, color: color, size: 30),
                const SizedBox(height: 6),
                Text(tab.shortLabel, style: RsText.label(12, color: color, spacing: 1)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
