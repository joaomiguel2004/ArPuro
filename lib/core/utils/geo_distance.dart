import 'dart:math' as math;

/// Raio máximo permitido para validar ("Eu também vi isso"), votar resolução
/// ou sinalizar foco falso no mapa (RF08).
const double communityValidationRadiusMeters = 5000.0;

/// Calcula a distância aproximada em metros entre duas coordenadas WGS84
/// usando a fórmula de Haversine.
double distanceBetweenMeters(
  double startLatitude,
  double startLongitude,
  double endLatitude,
  double endLongitude,
) {
  const earthRadiusMeters = 6371000.0;
  final dLat = _toRadians(endLatitude - startLatitude);
  final dLng = _toRadians(endLongitude - startLongitude);
  final lat1 = _toRadians(startLatitude);
  final lat2 = _toRadians(endLatitude);

  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1) *
          math.cos(lat2) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadiusMeters * c;
}

bool isWithinCommunityValidationRadius({
  required double userLatitude,
  required double userLongitude,
  required double targetLatitude,
  required double targetLongitude,
}) =>
    distanceBetweenMeters(
      userLatitude,
      userLongitude,
      targetLatitude,
      targetLongitude,
    ) <=
    communityValidationRadiusMeters;

double _toRadians(double degrees) => degrees * (math.pi / 180);
