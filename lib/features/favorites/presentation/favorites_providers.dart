import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../map/domain/map_place.dart';
import '../data/favorite_places_repository.dart';
import '../domain/favorite_place.dart';

final favoritePlacesRepositoryProvider = Provider<FavoritePlacesRepository>(
  (ref) => const LocalFavoritePlacesRepository(),
);

/// Lista local de locais favoritos monitorados pelo usuário.
class FavoritePlacesNotifier extends AsyncNotifier<List<FavoritePlace>> {
  FavoritePlacesRepository get _repository =>
      ref.read(favoritePlacesRepositoryProvider);

  @override
  Future<List<FavoritePlace>> build() async {
    try {
      return await _repository.loadFavorites();
    } catch (_) {
      return const [];
    }
  }

  static String idForCoordinates(double lat, double lng) =>
      '${lat.toStringAsFixed(3)},${lng.toStringAsFixed(3)}';

  bool containsPlace(MapPlace place) {
    final targetId = idForCoordinates(place.latitude, place.longitude);
    return (state.asData?.value ?? const []).any((p) => p.id == targetId);
  }

  Future<bool> toggleMapPlace(MapPlace place) async {
    final id = idForCoordinates(place.latitude, place.longitude);
    final current = state.asData?.value ?? await future;
    final exists = current.any((p) => p.id == id);
    final updated = exists
        ? [
            for (final item in current)
              if (item.id != id) item,
          ]
        : [
            FavoritePlace(
              id: id,
              name: place.name,
              subtitle: place.subtitle,
              latitude: place.latitude,
              longitude: place.longitude,
              addedAt: DateTime.now(),
            ),
            ...current,
          ];
    state = AsyncData(updated);
    try {
      await _repository.saveFavorites(updated);
    } catch (_) {
      // Mantém em memória caso a gravação local falhe.
    }
    return !exists;
  }

  Future<void> remove(String id) async {
    final current = state.asData?.value ?? await future;
    final updated = [
      for (final item in current)
        if (item.id != id) item,
    ];
    state = AsyncData(updated);
    if (ref.read(selectedFavoritePlaceProvider)?.id == id) {
      ref.read(selectedFavoritePlaceProvider.notifier).state = null;
    }
    try {
      await _repository.saveFavorites(updated);
    } catch (_) {}
  }
}

final favoritePlacesProvider =
    AsyncNotifierProvider<FavoritePlacesNotifier, List<FavoritePlace>>(
      FavoritePlacesNotifier.new,
    );

/// Quando diferente de `null`, a Home e o Guia de Saúde exibem os dados do
/// local favorito selecionado em vez do GPS atual.
final selectedFavoritePlaceProvider = StateProvider<FavoritePlace?>(
  (ref) => null,
);
