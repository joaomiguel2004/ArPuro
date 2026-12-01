import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/favorite_place.dart';

class LocalFavoritePlacesRepository implements FavoritePlacesRepository {
  static const _key = 'favorite_places_v1';

  const LocalFavoritePlacesRepository();

  @override
  Future<List<FavoritePlace>> loadFavorites() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(_key);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final item in decoded) ?_fromJson(item),
      ];
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> saveFavorites(List<FavoritePlace> places) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _key,
      jsonEncode([for (final place in places) _toJson(place)]),
    );
  }

  static Map<String, Object?> _toJson(FavoritePlace place) => {
    'id': place.id,
    'name': place.name,
    'subtitle': place.subtitle,
    'lat': place.latitude,
    'lng': place.longitude,
    'addedAt': place.addedAt.millisecondsSinceEpoch,
  };

  static FavoritePlace? _fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final subtitle = raw['subtitle'];
    final lat = raw['lat'];
    final lng = raw['lng'];
    final addedAt = raw['addedAt'];
    if (id is! String ||
        name is! String ||
        subtitle is! String ||
        lat is! num ||
        lng is! num ||
        addedAt is! int) {
      return null;
    }
    return FavoritePlace(
      id: id,
      name: name,
      subtitle: subtitle,
      latitude: lat.toDouble(),
      longitude: lng.toDouble(),
      addedAt: DateTime.fromMillisecondsSinceEpoch(addedAt),
    );
  }
}
