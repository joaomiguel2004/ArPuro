/// Vento atual a 10 m de altura (Open-Meteo).
class WindReading {
  /// Velocidade em km/h.
  final double speedKmh;

  /// Direção de onde o vento vem, em graus (0° = norte, 90° = leste),
  /// pela convenção meteorológica.
  final double fromDegrees;

  final DateTime observedAt;

  const WindReading({
    required this.speedKmh,
    required this.fromDegrees,
    required this.observedAt,
  });

  static const _compass = ['N', 'NE', 'L', 'SE', 'S', 'SO', 'O', 'NO'];

  /// Ponto cardeal de onde o vento vem, em português (N, NE, L, SE...).
  String get fromLabel {
    final normalized = fromDegrees % 360;
    final index = ((normalized + 22.5) ~/ 45) % 8;
    return _compass[index];
  }

  /// Para onde o vento sopra (e a fumaça vai), em graus.
  double get towardDegrees => (fromDegrees + 180) % 360;
}

abstract interface class WindDataSource {
  Future<WindReading> fetchCurrent({
    required double latitude,
    required double longitude,
  });
}
