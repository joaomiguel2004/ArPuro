typedef GeoPoint = ({double latitude, double longitude});

/// Contrato da camada de domínio para captura de localização na câmera.
abstract class LocationService {
  const LocationService();

  Future<GeoPoint?> getCurrentLocation();
}
