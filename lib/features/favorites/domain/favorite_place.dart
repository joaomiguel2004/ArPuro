/// Local monitorado salvo como favorito apenas no aparelho (RNF02).
class FavoritePlace {
  final String id;
  final String name;
  final String subtitle;
  final double latitude;
  final double longitude;
  final DateTime addedAt;

  const FavoritePlace({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.latitude,
    required this.longitude,
    required this.addedAt,
  });

  String get displayName => subtitle.isEmpty ? name : '$name, $subtitle';
}

abstract interface class FavoritePlacesRepository {
  Future<List<FavoritePlace>> loadFavorites();
  Future<void> saveFavorites(List<FavoritePlace> places);
}
