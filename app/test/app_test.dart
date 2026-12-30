import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nav_core/nav_core.dart';
import 'package:obd_core/obd_core.dart';
import 'package:obd_core/sim.dart';
import 'package:rs_data/rs_data.dart';
import 'package:rs_monitor/app/providers.dart';
import 'package:rs_monitor/app/services.dart';
import 'package:rs_monitor/main.dart';
import 'package:rs_monitor/ui/widgets/tachometer.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sobe o app com o simulador rodando de verdade e desenha cada layout do design.
void main() {
  late AppServices services;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'autoConnect': false});
  });

  Future<void> boot(WidgetTester tester, Size size, {List<Override> overrides = const [], LocationService? location}) async {
    await tester.binding.setSurfaceSize(size);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    await tester.runAsync(() async {
      services = await AppServices.create(database: RsDatabase(NativeDatabase.memory()), location: location ?? _FakeLocation());
      services.client.setProfile('teste', ReadProfile.dashboard);
      await services.client.start(() => SimulatedTransport(baseLatencyMs: 10, perPidLatencyMs: 2));
      await services.client.statusStream.firstWhere((s) => s.phase == ConnectionPhase.reading);
      // Passa da marcha lenta (12 s) para ter rotação e velocidade.
      await services.client.readings.firstWhere((r) => r.def == Pids.rpm);
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services), ...overrides],
      child: const RsMonitorApp(),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 800)));
    await tester.pump();
  }

  Future<void> shutdown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    // O drift encerra as consultas "watch" com um timer; deixa ele rodar antes de fechar o banco.
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() async {
      await services.client.dispose();
      await services.db.close();
    });
    tester.view.reset();
  }

  testWidgets('celular em pé: as quatro abas desenham sem estourar', (tester) async {
    await boot(tester, const Size(390, 844));
    expect(find.text('ELM327 · ', findRichText: true, skipOffstage: false), findsNothing);
    expect(find.text('RPM'), findsWidgets);

    for (final tab in ['TELEMETRIA', 'DIAGNÓSTICO', 'PERFORMANCE', 'PAINEL']) {
      await tester.tap(find.text(tab).last);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: tab);
    }

    await tester.tap(find.text('DIAGNÓSTICO').last);
    await tester.pump();
    await tester.tap(find.text('LER CÓDIGOS'));
    await tester.runAsync(() => services.client.statusStream.firstWhere((s) => s.phase == ConnectionPhase.reading));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    expect(find.text('P0340'), findsOneWidget);
    expect(find.text('P0171'), findsOneWidget);

    await shutdown(tester);
  });

  testWidgets('Painel com 8 sensores em tela baixa: conta-giros não encolhe, o Painel rola', (tester) async {
    SharedPreferences.setMockInitialValues({
      'autoConnect': false,
      'dashboardSensors': [...Pids.defaultDashboard, 'lambda', 'fuelLevel'],
    });
    // 360 dp de largura (SM-S942B) e a altura que sobra entre as barras do sistema e as abas, um pouco menor.
    await boot(tester, const Size(360, 640));
    expect(tester.takeException(), isNull);

    final dial = tester.getSize(find.byType(Tachometer));
    expect(dial.width, greaterThanOrEqualTo(220), reason: 'antes ficava com ~50 dp de altura sobrando');

    // O último cartão está abaixo da dobra e aparece rolando o Painel.
    final last = find.text('NÍVEL DO TANQUE', skipOffstage: false);
    expect(last, findsOneWidget);
    await tester.scrollUntilVisible(last, 200, scrollable: find.byType(Scrollable).first);
    expect(tester.takeException(), isNull);

    await shutdown(tester);
  });

  testWidgets('celular deitado: Modo direção', (tester) async {
    await boot(tester, const Size(844, 390));
    expect(find.text('KM/H'), findsOneWidget);
    expect(find.bySemanticsLabel('Sair do modo direção'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shutdown(tester);
  });

  testWidgets('central 1280×720', (tester) async {
    await boot(tester, const Size(1280, 720));
    expect(find.text('FALHAS'), findsOneWidget);
    expect(find.text('REC'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('TELEMETRIA'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await shutdown(tester);
  });

  testWidgets('escolher sensores do Painel', (tester) async {
    await boot(tester, const Size(390, 844));
    await tester.tap(find.byTooltip('Escolher sensores do Painel'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('SENSORES DO PAINEL'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Tira "Carga" e coloca "Etanol no tanque" (está lá embaixo, em Combustível).
    await tester.tap(find.byTooltip('Tirar do Painel').last);
    await tester.pump();
    final ethanol = find.text('Etanol no tanque (%)');
    await tester.scrollUntilVisible(ethanol, 300, scrollable: find.byType(Scrollable).last);
    await tester.tap(ethanol);
    await tester.pump();
    expect(services.settings.dashboardSensors.last, 'ethanol');
    expect(services.settings.dashboardSensors, isNot(contains('load')));

    await tester.pageBack();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('ETANOL NO TANQUE'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shutdown(tester);
  });

  testWidgets('tela de conexão', (tester) async {
    await boot(tester, const Size(390, 844));
    await tester.tap(find.bySemanticsLabel(RegExp('^Conexão')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100)); // animação da rota
    }
    expect(find.text('CONEXÃO'), findsOneWidget);
    expect(find.text('Protocolo'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shutdown(tester);
  });

  testWidgets('aba Mapa sem região instalada mostra o GPS e a velocidade', (tester) async {
    final gps = _FakeLocation();
    await boot(tester, const Size(390, 844), location: gps, overrides: [
      localRegionsProvider.overrideWith((ref) async => const []),
    ]);
    await tester.tap(find.text('MAPA').last);
    await tester.pump();
    await tester.pump();
    expect(find.text('Nenhum mapa offline instalado'), findsOneWidget);
    expect(find.text('SEM MAPA OFFLINE'), findsOneWidget);
    expect(gps.tracking, isTrue);

    gps.emit(VehicleLocation(
      position: const GeoPoint(latitude: -22.3147, longitude: -49.0606),
      accuracyMeters: 4,
      timestamp: DateTime.now(),
      speedMps: 15,
      headingDegrees: 90,
    ));
    // GPS → VehicleTracker (criado no runAsync: os eventos andam no laço real) → tela.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(find.text('GPS ±4 m'), findsOneWidget);
    expect(find.text('54'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Sair da aba desliga o GPS.
    await tester.tap(find.text('PAINEL').last);
    await tester.pump();
    expect(gps.tracking, isFalse);
    await shutdown(tester);
  });
}

class _FakeLocation implements LocationService {
  final _locations = StreamController<VehicleLocation>.broadcast();
  final _states = StreamController<GpsState>.broadcast();
  bool tracking = false;
  GpsState _state = GpsState.searching;

  void emit(VehicleLocation loc) {
    _state = GpsState.active;
    _states.add(_state);
    _locations.add(loc);
  }

  @override
  Stream<VehicleLocation> get locationStream => _locations.stream;

  @override
  Stream<GpsState> get stateStream => _states.stream;

  @override
  GpsState get state => _state;

  @override
  Future<VehicleLocation?> getCurrentLocation() async => null;

  @override
  Future<void> startTracking() async => tracking = true;

  @override
  Future<void> stopTracking() async => tracking = false;
}
