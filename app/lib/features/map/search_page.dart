import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nav_core/nav_core.dart';

import '../../app/providers.dart';
import '../../ui/theme.dart';
import '../navigation/nav_format.dart';

/// Busca de destino: endereço ou lugar (Nominatim, precisa de internet), coordenadas (offline) e destinos recentes
/// (offline). Devolve o [GeocodingResult] escolhido pelo `Navigator.pop`.
///
/// A busca só sai ao confirmar (tecla de busca do teclado ou o botão): a política do Nominatim proíbe autocompletar.
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key, this.near});

  /// Posição atual: puxa os resultados para perto e mostra a distância.
  final GeoPoint? near;

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _text = TextEditingController();
  List<GeocodingResult>? _results;
  bool _searching = false;
  GeocodingException? _error;
  late List<GeocodingResult> _recent = ref.read(recentDestinationsProvider).load();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _text.text.trim();
    if (query.isEmpty || _searching) return;
    FocusScope.of(context).unfocus();
    final coords = parseCoordinates(query);
    if (coords != null) {
      setState(() {
        _error = null;
        _results = [
          GeocodingResult(
            title: 'Coordenada',
            subtitle: '${coords.latitude.toStringAsFixed(5)}, ${coords.longitude.toStringAsFixed(5)}',
            position: coords,
            source: 'coords',
          ),
        ];
      });
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final results = await ref.read(geocodingServiceProvider).search(query, near: widget.near);
      if (!mounted) return;
      setState(() => _results = results);
    } on GeocodingException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _results = null;
      });
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _removeRecent(GeocodingResult r) async {
    await ref.read(recentDestinationsProvider).remove(r);
    setState(() => _recent = ref.read(recentDestinationsProvider).load());
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final results = _results;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Voltar',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _text,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _search(),
                      style: RsText.body(17),
                      decoration: InputDecoration(
                        hintText: 'Endereço, lugar ou coordenada',
                        filled: true,
                        fillColor: RsColors.surface,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: RsColors.chipBorder)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: RsColors.chipBorder)),
                        suffixIcon: IconButton(
                          tooltip: 'Buscar',
                          icon: _searching
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                              : Icon(Icons.search, color: accent),
                          onPressed: _searching ? null : _search,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  if (_error case final e?) _ErrorBox(error: e),
                  if (results != null && results.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text('Nada encontrado. Tente com cidade (ex.: "Rua Araújo Leite, Bauru").',
                          style: RsText.body(14, color: RsColors.muted)),
                    ),
                  if (results != null)
                    for (final r in results) _ResultTile(result: r, near: widget.near, onTap: () => Navigator.of(context).pop(r)),
                  if (results == null && _recent.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                      child: Text('RECENTES', style: RsText.label(12)),
                    ),
                    for (final r in _recent)
                      _ResultTile(
                        result: r,
                        near: widget.near,
                        onTap: () => Navigator.of(context).pop(r),
                        onRemove: () => unawaited(_removeRecent(r)),
                      ),
                  ],
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                    child: Text(
                      'A busca de endereços usa o Nominatim (© colaboradores do OpenStreetMap) e precisa de internet. '
                      'Sem conexão: destinos recentes, coordenadas ("-22.3246, -49.0731") ou toque e segure no mapa.',
                      style: RsText.body(12, color: RsColors.muted2),
                    ),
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

class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.result, required this.near, required this.onTap, this.onRemove});

  final GeocodingResult result;
  final GeoPoint? near;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final distance = near == null ? null : distanceMeters(near!, result.position);
    return ListTile(
      leading: Icon(switch (result.source) {
        'recent' => Icons.history,
        'coords' => Icons.my_location,
        _ => Icons.place_outlined,
      }),
      title: Text(result.title, style: RsText.body(16), maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [if (distance != null) formatDistance(distance), if (result.subtitle.isNotEmpty) result.subtitle].join(' · '),
        style: RsText.body(13, color: RsColors.muted),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: onRemove == null
          ? null
          : IconButton(tooltip: 'Tirar dos recentes', icon: const Icon(Icons.close, size: 18), onPressed: onRemove),
      onTap: onTap,
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.error});

  final GeocodingException error;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: RsColors.warnBg,
          border: Border.all(color: RsColors.warnBorder),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          switch (error.code) {
            GeocodingError.offline => 'Sem internet: a busca de endereços precisa de conexão. Use um destino recente, '
                'digite coordenadas ou toque e segure no mapa (a rota continua offline).',
            GeocodingError.service => error.message,
          },
          style: RsText.body(14, color: RsColors.warnText),
        ),
      );
}
