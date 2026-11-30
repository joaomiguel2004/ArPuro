/// Lugar encontrado pela busca de bairro/cidade.
class MapPlace {
  /// Nome curto (ex.: "Jardins").
  final String name;

  /// Contexto para diferenciar lugares de mesmo nome (ex.: "Aracaju, Sergipe").
  final String subtitle;
  final double latitude;
  final double longitude;

  const MapPlace({
    required this.name,
    required this.subtitle,
    required this.latitude,
    required this.longitude,
  });
}

abstract interface class PlaceSearchDataSource {
  /// Busca lugares pelo nome, priorizando os próximos de [nearLatitude] /
  /// [nearLongitude].
  Future<List<MapPlace>> search(
    String query, {
    required double nearLatitude,
    required double nearLongitude,
  });
}

/// Posição do usuário com a margem de erro informada pelo aparelho.
class UserPosition {
  final double latitude;
  final double longitude;

  /// Raio de incerteza em metros; `null` quando o aparelho não informa.
  final double? accuracyMeters;

  const UserPosition({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
  });
}

/// Pede ao aparelho uma posição de alta precisão para o mapa.
abstract interface class PreciseLocationSource {
  /// Retorna `null` sem permissão, com a localização desligada ou sem
  /// resposta a tempo. Nunca abre o pedido de permissão (a Home já faz isso).
  Future<UserPosition?> current();
}
