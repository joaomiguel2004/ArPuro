import 'air_quality.dart';
import 'air_quality_repository.dart';
import 'home_location.dart';

/// Caso de uso que obtém o índice de qualidade do ar para a localização atual.
class GetCurrentAirQuality {
  final AirQualityRepository _repository;

  const GetCurrentAirQuality(this._repository);

  Future<HomeAirQuality> call(
    HomeLocation location, {
    bool forceRefresh = false,
  }) => _repository.getCurrent(location, forceRefresh: forceRefresh);
}
