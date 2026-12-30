import 'dart:convert';

import 'package:flutter/material.dart';

import '../../ui/theme.dart';

/// Fonte do veículo: atualizada a cada leitura do GPS com `setGeoJsonSource`.
const vehicleSourceId = 'rs-vehicle';

/// Linha da rota ativa (LineString) e marcador do destino (Point).
const routeSourceId = 'rs-route';
const destinationSourceId = 'rs-destination';

/// Ícone da seta do veículo, adicionado com `addImage` quando o estilo carrega.
const vehicleArrowImage = 'rs-vehicle-arrow';

const _emptyGeoJson = {'type': 'FeatureCollection', 'features': <Object>[]};

/// Fontes (glifos) empacotadas nos assets do app — o Android as lê pelo AssetManager, sem rede.
const _glyphs = 'asset://flutter_assets/assets/map/fonts/{fontstack}/{range}.pbf';

String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// Estilo escuro do RS Monitor sobre o esquema de camadas do Protomaps (v4), lido de um PMTiles local.
///
/// [pmtilesPath] é o caminho absoluto do arquivo no armazenamento do app: o MapLibre precisa ler por faixas, o que
/// não funciona dentro dos assets do APK.
///
/// [includeVehicle] falso tira a seta desenhada pelo estilo: os mapas que usam o "puck" nativo do MapLibre (que anima
/// entre leituras) não precisam dela.
String buildMapStyle({required String pmtilesPath, required Color accent, bool includeVehicle = true}) {
  const regular = ['NotoSans-Regular'];
  const medium = ['NotoSans-Medium'];
  const bg = '#05070A';
  const land = '#0A0F15';
  const water = '#0B1A2E';
  const roadLabel = '#8A97A8';

  List<Object> width(List<num> stops) => [
    'interpolate',
    ['exponential', 1.6],
    ['zoom'],
    ...stops,
  ];
  Map<String, Object> road(
    String id,
    Object filter,
    String color,
    List<num> stops, {
    double? minzoom,
    List<num>? dash,
  }) => {
    'id': id,
    'type': 'line',
    'source': 'protomaps',
    'source-layer': 'roads',
    'minzoom': ?minzoom,
    'filter': filter,
    'layout': {'line-cap': 'round', 'line-join': 'round'},
    'paint': {'line-color': color, 'line-width': width(stops), 'line-dasharray': ?dash},
  };
  Map<String, Object> casing(String id, Object filter, List<num> stops, {double? minzoom}) => {
    'id': id,
    'type': 'line',
    'source': 'protomaps',
    'source-layer': 'roads',
    'minzoom': ?minzoom,
    'filter': filter,
    'layout': {'line-cap': 'round', 'line-join': 'round'},
    'paint': {'line-color': bg, 'line-width': width(stops), 'line-gap-width': 0},
  };
  List<Object> kind(String k) => [
    '==',
    ['get', 'kind'],
    k,
  ];
  final notTunnel = [
    '!',
    [
      'to-boolean',
      ['get', 'is_tunnel'],
    ],
  ];

  final style = {
    'version': 8,
    'name': 'RS Monitor escuro',
    'glyphs': _glyphs,
    'sources': {
      'protomaps': {
        'type': 'vector',
        'url': 'pmtiles://file://$pmtilesPath',
        'attribution': '© OpenStreetMap · Protomaps',
      },
      vehicleSourceId: {'type': 'geojson', 'data': _emptyGeoJson},
      routeSourceId: {'type': 'geojson', 'data': _emptyGeoJson, 'lineMetrics': false},
      destinationSourceId: {'type': 'geojson', 'data': _emptyGeoJson},
    },
    'layers': [
      {
        'id': 'background',
        'type': 'background',
        'paint': {'background-color': bg},
      },
      {
        'id': 'earth',
        'type': 'fill',
        'source': 'protomaps',
        'source-layer': 'earth',
        'paint': {'fill-color': land},
      },
      {
        'id': 'landuse-green',
        'type': 'fill',
        'source': 'protomaps',
        'source-layer': 'landuse',
        'filter': [
          'in',
          ['get', 'kind'],
          [
            'literal',
            [
              'park',
              'forest',
              'wood',
              'nature_reserve',
              'grass',
              'garden',
              'golf_course',
              'recreation_ground',
              'cemetery',
            ],
          ],
        ],
        'paint': {'fill-color': '#0B1712', 'fill-opacity': 0.9},
      },
      {
        'id': 'landuse-urban',
        'type': 'fill',
        'source': 'protomaps',
        'source-layer': 'landuse',
        'filter': [
          'in',
          ['get', 'kind'],
          [
            'literal',
            ['hospital', 'school', 'university', 'college', 'industrial', 'military', 'airport', 'aerodrome'],
          ],
        ],
        'paint': {'fill-color': '#0E141C'},
      },
      {
        'id': 'water',
        'type': 'fill',
        'source': 'protomaps',
        'source-layer': 'water',
        'filter': [
          '==',
          ['geometry-type'],
          'Polygon',
        ],
        'paint': {'fill-color': water},
      },
      {
        'id': 'water-lines',
        'type': 'line',
        'source': 'protomaps',
        'source-layer': 'water',
        'filter': [
          '==',
          ['geometry-type'],
          'LineString',
        ],
        'paint': {
          'line-color': water,
          'line-width': width([9, 0.5, 15, 3, 18, 8]),
        },
      },
      {
        'id': 'buildings',
        'type': 'fill',
        'source': 'protomaps',
        'source-layer': 'buildings',
        'minzoom': 14,
        'paint': {'fill-color': '#111821', 'fill-outline-color': '#18222E'},
      },
      {
        'id': 'boundaries',
        'type': 'line',
        'source': 'protomaps',
        'source-layer': 'boundaries',
        'paint': {
          'line-color': '#2A3644',
          'line-width': 1,
          'line-dasharray': [3, 2],
        },
      },
      road('roads-path', kind('path'), '#18212B', [14, 0.5, 18, 3], minzoom: 14, dash: [2, 1.5]),
      road('roads-other', kind('other'), '#1A232E', [13, 0.5, 18, 8], minzoom: 13),
      casing('roads-minor-casing', ['all', kind('minor_road'), notTunnel], [12, 1, 15, 4.5, 18, 17], minzoom: 12),
      road('roads-minor', kind('minor_road'), '#232D3A', [12, 0.5, 15, 3, 18, 14], minzoom: 12),
      casing('roads-major-casing', ['all', kind('major_road'), notTunnel], [9, 1, 12, 2.5, 15, 8, 18, 28], minzoom: 9),
      road('roads-major', kind('major_road'), '#34404F', [9, 0.5, 12, 1.5, 15, 6, 18, 24], minzoom: 9),
      casing('roads-highway-casing', ['all', kind('highway'), notTunnel], [6, 1, 12, 3.5, 15, 10, 18, 34]),
      road('roads-highway', kind('highway'), '#4A5A70', [6, 0.5, 12, 2, 15, 8, 18, 30]),
      road('roads-rail', kind('rail'), '#2A3442', [12, 0.5, 18, 2], minzoom: 12, dash: [3, 3]),
      {
        'id': 'roads-labels',
        'type': 'symbol',
        'source': 'protomaps',
        'source-layer': 'roads',
        'minzoom': 13,
        'filter': [
          'in',
          ['get', 'kind'],
          [
            'literal',
            ['highway', 'major_road', 'minor_road'],
          ],
        ],
        'layout': {
          'symbol-placement': 'line',
          'text-field': [
            'coalesce',
            ['get', 'name'],
            ['get', 'ref'],
          ],
          'text-font': regular,
          'text-size': [
            'interpolate',
            ['linear'],
            ['zoom'],
            13,
            10,
            18,
            14,
          ],
          'text-max-angle': 30,
        },
        'paint': {'text-color': roadLabel, 'text-halo-color': bg, 'text-halo-width': 1.5},
      },
      {
        'id': 'places-neighbourhood',
        'type': 'symbol',
        'source': 'protomaps',
        'source-layer': 'places',
        'minzoom': 12,
        'filter': [
          'in',
          ['get', 'kind'],
          [
            'literal',
            ['neighbourhood', 'macrohood'],
          ],
        ],
        'layout': {
          'text-field': ['get', 'name'],
          'text-font': regular,
          'text-size': 11,
          'text-transform': 'uppercase',
          'text-letter-spacing': 0.08,
        },
        'paint': {'text-color': '#6B7888', 'text-halo-color': bg, 'text-halo-width': 1.5},
      },
      {
        'id': 'places-locality',
        'type': 'symbol',
        'source': 'protomaps',
        'source-layer': 'places',
        'filter': [
          'all',
          kind('locality'),
          [
            '<=',
            ['get', 'min_zoom'],
            [
              '+',
              ['zoom'],
              1,
            ],
          ],
        ],
        'layout': {
          'text-field': ['get', 'name'],
          'text-font': medium,
          'text-size': [
            'interpolate',
            ['linear'],
            ['zoom'],
            6,
            11,
            12,
            16,
          ],
        },
        'paint': {'text-color': '#C9D3DF', 'text-halo-color': bg, 'text-halo-width': 2},
      },
      // Rota acima das vias e abaixo dos nomes de cidade e do veículo.
      {
        'id': 'route-casing',
        'type': 'line',
        'source': routeSourceId,
        'layout': {'line-cap': 'round', 'line-join': 'round'},
        'paint': {
          'line-color': bg,
          'line-width': width([8, 4, 13, 8, 16, 14, 19, 30]),
          'line-opacity': 0.9,
        },
      },
      {
        'id': 'route-line',
        'type': 'line',
        'source': routeSourceId,
        'layout': {'line-cap': 'round', 'line-join': 'round'},
        'paint': {
          'line-color': _hex(accent),
          'line-width': width([8, 2.5, 13, 5, 16, 9, 19, 20]),
        },
      },
      {
        'id': 'destination',
        'type': 'circle',
        'source': destinationSourceId,
        'paint': {
          'circle-radius': 9,
          'circle-color': '#F4F8FC',
          'circle-stroke-width': 5,
          'circle-stroke-color': _hex(accent),
        },
      },
      if (includeVehicle) ...[
        // Veículo por cima de tudo: halo + seta girada pelo rumo do GPS.
        {
          'id': 'vehicle-halo',
          'type': 'circle',
          'source': vehicleSourceId,
          'paint': {
            'circle-radius': 18,
            'circle-color': _hex(accent),
            'circle-opacity': [
              'case',
              ['get', 'weak'],
              0.10,
              0.22,
            ],
            'circle-stroke-width': 1,
            'circle-stroke-color': _hex(accent),
            'circle-stroke-opacity': [
              'case',
              ['get', 'weak'],
              0.25,
              0.5,
            ],
          },
        },
        {
          'id': 'vehicle-arrow',
          'type': 'symbol',
          'source': vehicleSourceId,
          'layout': {
            'icon-image': vehicleArrowImage,
            'icon-rotate': ['get', 'heading'],
            'icon-rotation-alignment': 'map',
            'icon-allow-overlap': true,
            'icon-ignore-placement': true,
          },
        },
      ],
    ],
  };
  return jsonEncode(style);
}

/// Cor de fundo do mapa, para a tela não piscar branca antes do estilo carregar.
const mapBackground = RsColors.bg;
