import 'air_quality.dart';
import 'home_location.dart';

/// Contrato da camada de domínio para consulta do índice de qualidade do ar.
abstract interface class AirQualityRepository {
  /// [forceRefresh] ignora a validade do cache e consulta a fonte de novo
  /// (ex.: quando o usuário puxa a tela para atualizar).
  Future<HomeAirQuality> getCurrent(
    HomeLocation location, {
    bool forceRefresh = false,
  });
}
