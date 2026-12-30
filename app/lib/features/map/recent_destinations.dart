import 'dart:convert';

import 'package:nav_core/nav_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Últimos destinos escolhidos pela busca. Ficam no aparelho e funcionam sem internet.
class RecentDestinations {
  RecentDestinations(this._prefs);

  static const _key = 'recentDestinations';
  static const max = 10;

  final SharedPreferences _prefs;

  List<GeocodingResult> load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return const [];
    try {
      return [
        for (final item in (jsonDecode(raw) as List).cast<Map<String, dynamic>>())
          GeocodingResult.fromJson(item).withSource('recent'),
      ];
    } on Object {
      return const []; // lista corrompida: recomeça vazia
    }
  }

  /// Põe no topo; o mesmo lugar (a menos de 50 m) não se repete.
  Future<List<GeocodingResult>> add(GeocodingResult result) async {
    final list = [
      result.withSource('recent'),
      ...load().where((r) => distanceMeters(r.position, result.position) >= 50),
    ].take(max).toList();
    await _prefs.setString(_key, jsonEncode([for (final r in list) r.toJson()]));
    return list;
  }

  Future<void> remove(GeocodingResult result) async {
    final list = load().where((r) => distanceMeters(r.position, result.position) >= 1).toList();
    await _prefs.setString(_key, jsonEncode([for (final r in list) r.toJson()]));
  }
}
