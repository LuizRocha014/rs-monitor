import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:nav_core/nav_core.dart';
import 'package:obd_core/obd_core.dart';

import '../../app/providers.dart';
import '../../platform/host_activity.dart';
import '../../ui/fmt.dart';
import '../../ui/theme.dart';
import '../navigation/active_route.dart';
import '../navigation/nav_format.dart';
import '../navigation/pose_feed.dart';
import '../navigation/vehicle_tracker.dart';
import '../offline_maps/local_regions.dart';
import '../offline_maps/regions_page.dart';
import 'map_style.dart';
import 'search_page.dart';

/// Aba Mapa: mapa offline, posição do GPS e câmera seguindo o veículo.
///
/// O GPS fica ligado enquanto esta tela (ou o mapa do Android Auto) existe. Destino e rota são os do
/// [ActiveRouteController], compartilhados com o carro.
class MapPage extends ConsumerStatefulWidget {
  const MapPage({super.key});

  @override
  ConsumerState<MapPage> createState() => _MapPageState();
}

class _MapPageState extends ConsumerState<MapPage> {
  late final VehicleTracker _tracker = ref.read(vehicleTrackerProvider);
  late final PoseFeed _poses = ref.read(servicesProvider).poseFeed;
  StreamSubscription<VehiclePose>? _poseSub;

  /// Enquadrando para seguir: o rastreio que cai nesse meio-tempo foi o próprio app, não um gesto.
  bool _reframing = false;

  /// Mapa já enquadrado com uma pose (zoom pela velocidade). Aberto antes do primeiro fix, enquadra quando ele chega.
  MapLibreMapController? _framedMap;
  late final ActiveRouteController _routes = ref.read(activeRouteProvider);
  StreamSubscription<TrackerState>? _trackerSub;
  StreamSubscription<ActiveRouteState>? _routeSub;
  StreamSubscription<void>? _activitySub;

  /// Muda quando uma Activity nova se liga ao motor: recria o mapa nativo (a view antiga fica em branco).
  int _mapGeneration = 0;

  MapLibreMapController? _map;
  bool _styleReady = false;
  bool _follow = true;
  late TrackerState _pos = _tracker.state;
  late ActiveRouteState _routeState = _routes.state;

  /// Dedos no mapa e quanto andaram desde que encostaram: arrastar ou pinçar solta o acompanhamento.
  /// Detectado aqui e não pelo `onCameraMoveStarted`, que no Android (composição Flutter) não marca o gesto.
  final _pointers = <int, Offset>{};
  static const _dragSlop = 12.0;

  LocalRegion? _chosenRegion;
  bool _chosenWithPosition = false;

  // Atalhos usados pelo build.
  GpsState get _gps => _pos.gps;
  VehicleLocation? get _last => _pos.last;
  GeoPoint? get _destination => _routeState.destination;
  String? get _destinationLabel => _routeState.label;
  RouteResult? get _route => _routeState.route;
  bool get _routing => _routeState.routing;
  RoutingException? get _routeError => _routeState.error;

  @override
  void initState() {
    super.initState();
    _trackerSub = _tracker.changes.listen(_onTracker);
    _routeSub = _routes.changes.listen(_onRoute);
    _poseSub = _poses.poses.listen(_onPose);
    // As poses ligam o GPS (VehicleTracker) junto.
    unawaited(_poses.acquire());
    _activitySub = HostActivity.instance.attached.listen((_) => unawaited(_onActivityAttached()));
  }

  /// App reaberto (Activity nova, mesmo motor): mapa novo e GPS religado.
  Future<void> _onActivityAttached() async {
    if (!mounted) return;
    setState(() {
      _mapGeneration++;
      _map = null;
      _styleReady = false;
    });
    await _tracker.restart();
  }

  @override
  void dispose() {
    unawaited(_trackerSub?.cancel());
    unawaited(_routeSub?.cancel());
    unawaited(_activitySub?.cancel());
    unawaited(_poseSub?.cancel());
    unawaited(_poses.release());
    super.dispose();
  }

  /// Estado do GPS (indicador, velocidade). A seta e a câmera andam pelas poses ([_onPose]).
  void _onTracker(TrackerState s) => setState(() => _pos = s);

  /// Pose a 5 Hz → "puck" nativo do MapLibre, que anima posição e câmera a 30 fps entre as poses.
  void _onPose(VehiclePose pose) {
    final map = _map;
    if (map == null || !_styleReady) return;
    unawaited(
      map
          .updateManualLocation(
            ManualLocationUpdate(
              target: LatLng(pose.position.latitude, pose.position.longitude),
              bearing: pose.bearing,
              speed: pose.speedMps,
              horizontalAccuracy: pose.accuracyMeters,
              timestamp: DateTime.now(),
            ),
          )
          .catchError((Object _) {}),
    );
    if (_follow && !_reframing && _framedMap != map) unawaited(_startFollowing());
  }

  /// Visão de navegação: segue o GPS com o rumo para cima, inclinada, e o carro no terço de baixo da tela.
  ///
  /// Zoom (pela velocidade) e inclinação entram antes de ligar o rastreio, que mantém os dois. Com o rastreio ligado o
  /// plugin não tem zoom próprio: qualquer `animateCamera` o desliga, e a inclinação pedida durante a transição é
  /// ignorada. Por isso, no celular, o zoom pela velocidade vale a cada "centralizar", não continuamente.
  Future<void> _startFollowing() async {
    final map = _map;
    // Um enquadramento por vez: dois ao mesmo tempo se cancelam (o trackingGps de um corta a animação do outro).
    if (map == null || !mounted || _reframing) return;
    final size = MediaQuery.sizeOf(context);
    _reframing = true;
    try {
      await map.updateContentInsets(EdgeInsets.only(top: size.height * 0.40, bottom: 120), true);
      final pose = _poses.last;
      if (pose != null) {
        _framedMap = map;
        await map.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(
              target: LatLng(pose.position.latitude, pose.position.longitude),
              zoom: autoZoomForSpeed(pose.speedMps * 3.6),
              bearing: pose.bearing,
              tilt: 45,
            ),
          ),
          duration: const Duration(milliseconds: 600),
        );
      } else {
        await map.animateCamera(CameraUpdate.tiltTo(45), duration: const Duration(milliseconds: 600));
      }
      if (!mounted || !_follow || _map != map) return;
      await map.updateMyLocationTrackingMode(MyLocationTrackingMode.trackingGps);
    } finally {
      _reframing = false;
    }
  }

  /// Rota mudou (aqui ou no Android Auto): redesenha; rota nova mostra-se inteira.
  void _onRoute(ActiveRouteState s) {
    final fresh = s.route != null && s.route != _routeState.route;
    setState(() {
      _routeState = s;
      if (fresh) _follow = false; // "centralizar" volta a seguir o carro
    });
    unawaited(_drawRoute());
    if (fresh) unawaited(_fitRoute(s.route!));
  }

  void _onPointerDown(PointerDownEvent e) => _pointers[e.pointer] = e.position;

  void _onPointerMove(PointerMoveEvent e) {
    final start = _pointers[e.pointer];
    if (start == null || !_follow) return;
    if ((e.position - start).distance > _dragSlop) setState(() => _follow = false);
  }

  void _onPointerEnd(PointerEvent e) => _pointers.remove(e.pointer);

  Future<void> _onStyleLoaded() async {
    final map = _map;
    if (map == null) return;
    _styleReady = true;
    await _drawRoute();
    final pose = _poses.last;
    // Com pose, _onPose já enquadra; sem, enquadra agora e de novo na primeira pose.
    if (pose != null) {
      _onPose(pose);
    } else if (_follow) {
      await _startFollowing();
    }
  }

  /// Toque longo no mapa ou busca: destino. A origem é a última posição exibível do GPS.
  Future<void> _planTo(GeoPoint destination, {String? label}) => _routes.planTo(destination, label: label);

  Future<void> _clearRoute() async => _routes.clear();

  Future<void> _drawRoute() async {
    final map = _map;
    if (map == null || !_styleReady) return;
    final route = _route;
    final dest = _destination;
    await map.setGeoJsonSource(routeSourceId, {
      'type': 'FeatureCollection',
      'features': [
        if (route != null)
          {
            'type': 'Feature',
            'geometry': {
              'type': 'LineString',
              'coordinates': [
                for (final g in route.geometry) [g.longitude, g.latitude],
              ],
            },
            'properties': <String, Object>{},
          },
      ],
    });
    await map.setGeoJsonSource(destinationSourceId, {
      'type': 'FeatureCollection',
      'features': [
        if (dest != null)
          {
            'type': 'Feature',
            'geometry': {
              'type': 'Point',
              'coordinates': [dest.longitude, dest.latitude],
            },
            'properties': <String, Object>{},
          },
      ],
    });
  }

  Future<void> _fitRoute(RouteResult route) async {
    final map = _map;
    if (map == null) return;
    var s = route.geometry.first.latitude, n = s, w = route.geometry.first.longitude, e = w;
    for (final g in route.geometry) {
      if (g.latitude < s) s = g.latitude;
      if (g.latitude > n) n = g.latitude;
      if (g.longitude < w) w = g.longitude;
      if (g.longitude > e) e = g.longitude;
    }
    // O enquadramento pelos limites mantém a inclinação, o rumo e o recuo da visão de navegação (a rota saía pelas
    // bordas): primeiro volta para cima, norte para cima e sem recuo.
    await map.updateContentInsets(EdgeInsets.zero, false);
    final cam = map.cameraPosition;
    if (cam != null && (cam.tilt != 0 || cam.bearing != 0)) {
      await map.animateCamera(
        CameraUpdate.newCameraPosition(CameraPosition(target: cam.target, zoom: cam.zoom)),
        duration: const Duration(milliseconds: 300),
      );
    }
    await map.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(southwest: LatLng(s, w), northeast: LatLng(n, e)),
        left: 48,
        right: 48,
        top: 140,
        bottom: 200,
      ),
      duration: const Duration(milliseconds: 700),
    );
  }

  /// Escolhida com a posição: trocar de região recria o mapa, então não muda a cada leitura. Sem GPS ainda, vale a
  /// maior; com o primeiro fix, escolhe de novo (a menor que contém, ex.: Bauru dentro de SP) e mantém enquanto a
  /// posição estiver dentro dela.
  LocalRegion? _mapRegion(List<LocalRegion> regions) {
    final pos = _last?.position;
    final chosen = _chosenRegion;
    final stillThere = chosen != null && regions.any((r) => r.id == chosen.id);
    if (stillThere && (pos == null ? true : _chosenWithPosition && (chosen.covers(pos) || chosen.manifest == null))) {
      return regions.firstWhere((r) => r.id == chosen.id);
    }
    _chosenWithPosition = pos != null;
    final next = regionForMap(regions, pos);
    if (next?.id != chosen?.id) {
      // Outra região = outro MapLibreMap (a chave muda): o controlador e o estilo antigos não valem mais.
      _map = null;
      _styleReady = false;
    }
    return _chosenRegion = next;
  }

  /// "Para onde?": abre a busca; o escolhido vira destino e entra nos recentes.
  Future<void> _openSearch() async {
    final chosen = await Navigator.of(
      context,
    ).push<GeocodingResult>(MaterialPageRoute(builder: (_) => SearchPage(near: _last?.position)));
    if (chosen == null || !mounted) return;
    if (chosen.source != 'coords') unawaited(ref.read(recentDestinationsProvider).add(chosen));
    // Sem rota (fora da região, sem GPS), ao menos leva o mapa até o destino.
    unawaited(
      _map?.animateCamera(
        CameraUpdate.newLatLngZoom(LatLng(chosen.position.latitude, chosen.position.longitude), 15),
        duration: const Duration(milliseconds: 600),
      ),
    );
    setState(() => _follow = false);
    await _planTo(chosen.position, label: chosen.title);
  }

  void _openRegions() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RegionsPage()));

  void _recenter() {
    setState(() => _follow = true);
    unawaited(_startFollowing());
  }

  @override
  Widget build(BuildContext context) {
    final maps = ref.watch(localRegionsProvider);
    return ColoredBox(
      color: mapBackground,
      child: Stack(
        fit: StackFit.expand,
        children: [
          switch (maps) {
            AsyncData(:final value) when value.isNotEmpty => _buildMap(_mapRegion(value)!),
            AsyncData() => _NoOfflineMap(
              onRetry: () => ref.invalidate(localRegionsProvider),
              onOpenRegions: _openRegions,
            ),
            AsyncError(:final error) => _Message(
              icon: Icons.error_outline,
              title: 'Falha ao abrir os mapas',
              body: '$error',
            ),
            _ => const Center(child: CircularProgressIndicator()),
          },
          Positioned(
            left: 12,
            right: 12,
            top: 12,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SearchPill(label: _destinationLabel, onTap: () => unawaited(_openSearch())),
                const SizedBox(height: 8),
                _TopBar(
                  gps: _gps,
                  last: _last,
                  region: _mapRegion(maps.value ?? const []),
                  onOpenRegions: _openRegions,
                  simulated: ref.watch(settingsProvider.select((s) => s.simulateGps)),
                ),
                const SizedBox(height: 8),
                // Parâmetros do motor sobre o mapa (widget próprio: as leituras a ~10 Hz não reconstroem o mapa).
                const _EngineStrip(),
              ],
            ),
          ),
          if (maps.value?.isNotEmpty ?? false)
            Positioned(
              left: 12,
              right: 12,
              bottom: 32,
              child: _RoutePanel(
                label: _destinationLabel,
                routing: _routing,
                route: _route,
                error: _routeError,
                hasDestination: _destination != null,
                onClear: _clearRoute,
              ),
            ),
          if (!_follow && _last != null)
            Positioned(
              right: 16,
              bottom: _destination != null ? 150 : 96,
              child: FloatingActionButton(
                tooltip: 'Centralizar no veículo',
                onPressed: _recenter,
                child: const Icon(Icons.my_location),
              ),
            ),
          if (maps.value?.isNotEmpty ?? false)
            Positioned(
              left: 10,
              bottom: 8,
              child: IgnorePointer(
                child: Text('© OpenStreetMap · Protomaps', style: RsText.body(10, color: RsColors.muted2)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMap(LocalRegion region) {
    final accent = Theme.of(context).colorScheme.primary;
    final last = _last;
    final map = MapLibreMap(
      key: ValueKey('${region.mapFile.path}#$_mapGeneration'),
      // Sem a seta do estilo: quem desenha o carro é o "puck" nativo (anima entre as poses).
      styleString: buildMapStyle(pmtilesPath: region.mapFile.path, accent: accent, includeVehicle: false),
      initialCameraPosition: CameraPosition(
        target: last != null
            ? LatLng(last.position.latitude, last.position.longitude)
            : const LatLng(-22.3147, -49.0606), // centro de Bauru até o primeiro fix
        zoom: 15,
      ),
      onMapCreated: (c) => _map = c,
      onStyleLoadedCallback: () => unawaited(_onStyleLoaded()),
      onMapLongClick: (_, latLng) =>
          unawaited(_planTo(GeoPoint(latitude: latLng.latitude, longitude: latLng.longitude))),
      trackCameraPosition: true,
      // Posição empurrada pelo app (GPS filtrado, previsto a 5 Hz, colado na rota); o SDK não liga o GPS próprio.
      locationSource: const ManualLocationSource(),
      myLocationEnabled: true,
      myLocationRenderMode: MyLocationRenderMode.gps,
      // O rastreio liga e desliga só pelo controlador (_startFollowing), depois de zoom e inclinação aplicados.
      myLocationTrackingMode: MyLocationTrackingMode.none,
      // Sem fillColor: no Android ele tinge a imagem inteira do modo GPS e a seta de direção some (sobra um disco).
      myLocationStyle: const MyLocationStyle(accuracyCircleEnabled: false),
      onCameraTrackingDismissed: () {
        if (_reframing) return; // fomos nós, enquadrando para seguir
        if (_follow && mounted) setState(() => _follow = false);
      },
      compassEnabled: false,
      attributionEnabled: false, // a atribuição fica no rodapé da tela (ODbL)
      tiltGesturesEnabled: false,
      minMaxZoomPreference: const MinMaxZoomPreference(4, 19),
      foregroundLoadColor: mapBackground,
    );
    return Listener(
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerEnd,
      onPointerCancel: _onPointerEnd,
      child: map,
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.gps,
    required this.last,
    required this.region,
    required this.onOpenRegions,
    this.simulated = false,
  });

  final GpsState gps;
  final VehicleLocation? last;
  final LocalRegion? region;
  final VoidCallback onOpenRegions;

  /// GPS de teste ligado (Conexão → Ferramentas).
  final bool simulated;

  @override
  Widget build(BuildContext context) {
    final speed = gps == GpsState.active || gps == GpsState.weak ? last?.speedKmh : null;
    // Os indicadores quebram linha em vez de encolher: com Spacer + Flexible cada um ficava com um terço da largura.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Chip(
                color: _gpsColor(gps),
                text: gpsLabel(gps, last, simulated: simulated),
                semantics: 'GPS',
              ),
              _Chip(
                color: region != null ? RsColors.ok : RsColors.warn,
                text: region != null ? 'OFFLINE · ${region!.label}' : 'SEM MAPA OFFLINE',
                semantics: 'Mapa offline',
                onTap: onOpenRegions,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _SpeedBadge(kmh: speed),
      ],
    );
  }
}

Color _gpsColor(GpsState s) => switch (s) {
  GpsState.active => RsColors.ok,
  GpsState.weak || GpsState.searching => RsColors.warn,
  _ => RsColors.danger,
};

class _Chip extends StatelessWidget {
  const _Chip({required this.color, required this.text, required this.semantics, this.onTap});

  final Color color;
  final String text;
  final String semantics;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$semantics: $text',
      button: onTap != null,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: ShapeDecoration(
            color: RsColors.surface.withValues(alpha: .92),
            shape: const StadiumBorder(side: BorderSide(color: RsColors.chipBorder)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  text,
                  style: RsText.label(12, color: RsColors.text2, spacing: .5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right, size: 16, color: RsColors.muted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Velocidade do GPS — rotulada para não confundir com a da ECU.
class _SpeedBadge extends StatelessWidget {
  const _SpeedBadge({required this.kmh});

  final double? kmh;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Velocidade GPS: ${kmh == null ? 'sem dado' : '${fmtNum(kmh!, 0)} km/h'}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        decoration: BoxDecoration(
          color: RsColors.surface.withValues(alpha: .92),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: RsColors.chipBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(kmh == null ? '--' : fmtNum(kmh!, 0), style: RsText.number(26)),
            Text('KM/H GPS', style: RsText.label(9, spacing: 1)),
          ],
        ),
      ),
    );
  }
}

/// Painel de baixo: dica, "calculando", resumo da rota ou erro do motor.
/// Campo "Para onde?" no alto do mapa: abre a busca.
class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.label, required this.onTap});

  final String? label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Semantics(
      button: true,
      label: 'Buscar destino',
      child: Material(
        color: RsColors.surface.withValues(alpha: .96),
        shape: const StadiumBorder(side: BorderSide(color: RsColors.chipBorder)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: SizedBox(
            height: 52,
            child: Row(
              children: [
                const SizedBox(width: 16),
                Icon(Icons.search, color: accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label ?? 'Para onde?',
                    style: RsText.body(16, color: label == null ? RsColors.muted : RsColors.text),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoutePanel extends StatelessWidget {
  const _RoutePanel({
    required this.label,
    required this.routing,
    required this.route,
    required this.error,
    required this.hasDestination,
    required this.onClear,
  });

  final String? label;
  final bool routing;
  final RouteResult? route;
  final RoutingException? error;
  final bool hasDestination;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    if (!hasDestination) {
      return Center(
        child: IgnorePointer(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: ShapeDecoration(
              color: RsColors.surface.withValues(alpha: .85),
              shape: const StadiumBorder(side: BorderSide(color: RsColors.chipBorder)),
            ),
            child: Text('Busque acima ou toque e segure no mapa', style: RsText.body(13, color: RsColors.muted)),
          ),
        ),
      );
    }
    final accent = Theme.of(context).colorScheme.primary;
    final Widget body;
    if (routing) {
      body = Row(
        children: [
          const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
          const SizedBox(width: 14),
          Expanded(
            child: Text('Calculando rota offline…', style: RsText.body(15, color: RsColors.text2)),
          ),
        ],
      );
    } else if (route != null) {
      final r = route!;
      body = Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: formatDistance(r.distanceMeters), style: RsText.number(30)),
                      TextSpan(text: '   ', style: RsText.body(14)),
                      TextSpan(
                        text: formatDuration(r.durationSeconds),
                        style: RsText.number(30, color: accent),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                if (label != null)
                  Text(
                    label!,
                    style: RsText.body(14, color: RsColors.text2),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                Text(
                  'ROTA OFFLINE · ${r.engine.toUpperCase()}',
                  style: RsText.label(10, spacing: 1),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          _ClearButton(onPressed: onClear),
        ],
      );
    } else {
      final e = error;
      body = Row(
        children: [
          const Icon(Icons.wrong_location_outlined, color: RsColors.warn),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              e == null ? 'Sem rota' : routingErrorText(e),
              style: RsText.body(14, color: RsColors.warnText),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _ClearButton(onPressed: onClear),
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: RsColors.surface.withValues(alpha: .96),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: RsColors.chipBorder),
      ),
      child: body,
    );
  }
}

class _ClearButton extends StatelessWidget {
  const _ClearButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    child: Text('ENCERRAR', style: RsText.label(13, color: RsColors.text2, spacing: 1)),
  );
}

class _NoOfflineMap extends StatelessWidget {
  const _NoOfflineMap({required this.onRetry, required this.onOpenRegions});

  final VoidCallback onRetry;
  final VoidCallback onOpenRegions;

  @override
  Widget build(BuildContext context) {
    return _Message(
      icon: Icons.map_outlined,
      title: 'Nenhum mapa offline instalado',
      body:
          'O mapa e as rotas funcionam sem internet a partir de uma região instalada no aparelho. '
          'Baixe uma em Regiões offline (ou copie pelo computador com tools/offline_maps/push-region.ps1).',
      action: Wrap(
        spacing: 8,
        alignment: WrapAlignment.center,
        children: [
          FilledButton.icon(
            onPressed: onOpenRegions,
            icon: const Icon(Icons.download),
            label: const Text('REGIÕES OFFLINE'),
          ),
          TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('PROCURAR DE NOVO')),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, required this.body, this.action});

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 72, 28, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: RsColors.muted),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: RsText.label(16, color: RsColors.text, spacing: .5),
            ),
            const SizedBox(height: 10),
            Text(
              body,
              textAlign: TextAlign.center,
              style: RsText.body(14, color: RsColors.muted),
            ),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

/// Faixa do motor sobre o mapa: rotação, os sensores do Painel e a velocidade da ECU (a do GPS fica no canto).
class _EngineStrip extends ConsumerWidget {
  const _EngineStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.snapshot();
    final settings = ref.watch(settingsProvider);
    final connected = snapshot.status.phase.isConnected;
    final defs = [
      Pids.rpm,
      ...settings.dashboardDefs.where((d) => d != Pids.rpm && d != Pids.speed).take(3),
      Pids.speed,
    ];
    return Semantics(
      label: 'Motor',
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(
          color: RsColors.surface.withValues(alpha: .92),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: RsColors.chipBorder),
        ),
        child: connected
            ? Row(
                children: [
                  for (final def in defs)
                    Expanded(
                      child: _EngineValue(
                        label: def == Pids.speed ? 'VEL. ECU' : def.label.toUpperCase(),
                        value: snapshot.value(def),
                        def: def,
                        stale: snapshot[def.key]?.freshness == SensorFreshness.stale,
                      ),
                    ),
                ],
              )
            : Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(color: RsColors.warn, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Motor: ${snapshot.status.message ?? 'OBD desconectado'}',
                      style: RsText.label(12, color: RsColors.text2, spacing: .5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _EngineValue extends StatelessWidget {
  const _EngineValue({required this.label, required this.value, required this.def, required this.stale});

  final String label;
  final double? value;
  final PidDef def;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final v = value;
    // Espaço à direita: sem ele os rótulos vizinhos encostavam ("TEMP. MOTORADMISSÃO").
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: RsText.label(9, spacing: .5), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: v == null ? '—' : fmtValue(def, v),
                    style: RsText.number(20, color: v == null || stale ? RsColors.muted : RsColors.text),
                  ),
                  if (def.unit.isNotEmpty)
                    TextSpan(
                      text: ' ${def.unit}',
                      style: RsText.body(10, color: RsColors.muted),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
