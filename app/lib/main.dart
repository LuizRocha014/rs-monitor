import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/providers.dart';
import 'app/services.dart';
import 'features/shell/home_shell.dart';
import 'platform/host_activity.dart';
import 'ui/theme.dart';

/// Roda no motor único (EngineHolder): com a tela aberta ou só com o Android Auto / serviço.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  HostActivity.install();
  final services = await AppServices.create();
  final settings = services.settings;
  if (settings.autoConnect && settings.adapterChosen) {
    unawaited(services.connection.connect(settings).catchError((Object e) => '$e'));
  }
  runApp(ProviderScope(
    overrides: [servicesProvider.overrideWithValue(services)],
    child: const RsMonitorApp(),
  ));
}

class RsMonitorApp extends ConsumerWidget {
  const RsMonitorApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(settingsProvider.select((s) => s.accent));
    return MaterialApp(
      title: 'RS Monitor',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(accent),
      home: const HomeShell(),
    );
  }
}
