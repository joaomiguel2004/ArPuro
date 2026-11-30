import 'air_quality.dart';
import 'home_location.dart';

/// Contrato da camada de domínio para consulta do índice de qualidade do ar.
abstract interface class AirQualityRepository {
  Future<HomeAirQuality> getCurrent(HomeLocation location);
}
