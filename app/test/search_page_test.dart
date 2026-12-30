import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nav_core/nav_core.dart';
import 'package:rs_monitor/app/providers.dart';
import 'package:rs_monitor/features/map/recent_destinations.dart';
import 'package:rs_monitor/features/map/search_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeGeocoder implements GeocodingService {
  final queries = <String>[];
  GeocodingException? fail;

  @override
  Future<List<GeocodingResult>> search(String query, {GeoPoint? near}) async {
    queries.add(query);
    if (fail != null) throw fail!;
    return const [
      GeocodingResult(
        title: 'Avenida Paulista, 1000',
        subtitle: 'Bela Vista · São Paulo · SP',
        position: GeoPoint(latitude: -23.5650, longitude: -46.6520),
      ),
    ];
  }
}

void main() {
  late _FakeGeocoder geocoder;
  late RecentDestinations recents;
  GeocodingResult? popped;

  Future<void> open(WidgetTester tester) async {
    popped = null;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        geocodingServiceProvider.overrideWithValue(geocoder),
        recentDestinationsProvider.overrideWithValue(recents),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async => popped = await Navigator.of(context).push<GeocodingResult>(
                  MaterialPageRoute(
                    builder: (_) => const SearchPage(near: GeoPoint(latitude: -22.3246, longitude: -49.0731)),
                  ),
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    geocoder = _FakeGeocoder();
    recents = RecentDestinations(await SharedPreferences.getInstance());
  });

  testWidgets('busca só ao confirmar, mostra distância e devolve o escolhido', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'Avenida Paulista 1000');
    await tester.pump();
    expect(geocoder.queries, isEmpty, reason: 'sem autocompletar (política do Nominatim)');

    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(geocoder.queries, ['Avenida Paulista 1000']);
    expect(find.text('Avenida Paulista, 1000'), findsOneWidget);
    expect(find.textContaining('km · Bela Vista'), findsOneWidget);

    await tester.tap(find.text('Avenida Paulista, 1000'));
    await tester.pumpAndSettle();
    expect(popped?.title, 'Avenida Paulista, 1000');
    expect(tester.takeException(), isNull);
  });

  testWidgets('sem internet: explica e oferece os caminhos offline', (tester) async {
    geocoder.fail = const GeocodingException(GeocodingError.offline, 'Sem conexão');
    await open(tester);
    await tester.enterText(find.byType(TextField), 'Unesp Bauru');
    await tester.tap(find.byTooltip('Buscar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sem internet'), findsOneWidget);
    expect(find.textContaining('toque e segure no mapa'), findsWidgets);
  });

  testWidgets('coordenada digitada funciona sem chamar a busca', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), '-22.3497, -49.0303');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(geocoder.queries, isEmpty);
    expect(find.text('Coordenada'), findsOneWidget);
    await tester.tap(find.text('Coordenada'));
    await tester.pumpAndSettle();
    expect(popped?.position, const GeoPoint(latitude: -22.3497, longitude: -49.0303));
  });

  testWidgets('recentes aparecem antes de buscar, sem repetir o mesmo lugar, e saem no X', (tester) async {
    const unesp = GeocodingResult(
      title: 'Bosque da UNESP',
      subtitle: 'Jardim Mary · Bauru · SP',
      position: GeoPoint(latitude: -22.3497, longitude: -49.0303),
    );
    await recents.add(unesp);
    await recents.add(unesp); // de novo: não duplica
    await open(tester);
    expect(find.text('RECENTES'), findsOneWidget);
    expect(find.text('Bosque da UNESP'), findsOneWidget);

    await tester.tap(find.byTooltip('Tirar dos recentes'));
    await tester.pumpAndSettle();
    expect(find.text('Bosque da UNESP'), findsNothing);
    expect(recents.load(), isEmpty);
  });
}
