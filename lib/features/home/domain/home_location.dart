class HomeLocation {
  final double latitude;
  final double longitude;
  final bool isLastKnown;
  final DateTime? positionTime;
  final bool permissionPermanentlyDenied;
  final String? customLabel;

  const HomeLocation({
    required this.latitude,
    required this.longitude,
    required this.isLastKnown,
    required this.positionTime,
    this.permissionPermanentlyDenied = false,
    this.customLabel,
  });

  HomeLocation withPermissionPermanentlyDenied() => HomeLocation(
    latitude: latitude,
    longitude: longitude,
    isLastKnown: isLastKnown,
    positionTime: positionTime,
    permissionPermanentlyDenied: true,
    customLabel: customLabel,
  );

  String get label =>
      customLabel ??
      (isLastKnown ? 'Última localização conhecida' : 'Localização atual');
}

class NoHomeLocationException implements Exception {
  const NoHomeLocationException();

  @override
  String toString() =>
      'Não há uma localização conhecida. Ative a localização e tente novamente.';
}

class LocationPermissionDeniedException implements Exception {
  const LocationPermissionDeniedException();

  @override
  String toString() =>
      'Permita o acesso à localização para encontrar sua região.';
}

class LocationPermissionPermanentlyDeniedException implements Exception {
  const LocationPermissionPermanentlyDeniedException();

  @override
  String toString() =>
      'A permissão de localização foi bloqueada. Ative-a nas configurações do app.';
}

/// Contrato da camada de domínio para obter a posição usada na Home e abrir
/// as configurações de permissão quando necessário.
abstract interface class HomeLocationRepository {
  Future<HomeLocation> getLocation();

  Future<bool> openAppSettings();
}
