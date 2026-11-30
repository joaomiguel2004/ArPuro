import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home/presentation/home_providers.dart';
import '../../report/presentation/report_providers.dart';
import '../data/seasonal_forecast_cache.dart';
import '../data/seasonal_forecast_repository.dart';
import '../domain/seasonal_forecast.dart';
import '../domain/seasonal_forecast_repository.dart';

final seasonalForecastDataSourceProvider = Provider<SeasonalForecastDataSource>(
  (ref) => OpenMeteoSeasonalDataSource(
    client: ref.watch(airQualityHttpClientProvider),
  ),
);

final seasonalForecastCacheProvider = Provider<SeasonalForecastCache>(
  (ref) => const SeasonalForecastCache(),
);

final seasonalForecastRepositoryProvider = Provider<SeasonalForecastRepository>(
  (ref) => CachedSeasonalForecastRepository(
    ref.watch(seasonalForecastDataSourceProvider),
    cache: ref.watch(seasonalForecastCacheProvider),
  ),
);

/// Combina o histórico sazonal real do Open-Meteo (4 meses equivalentes do ano
/// anterior para o GPS atual) com as ocorrências reais registradas no Firestore.
final seasonalForecastProvider = FutureProvider<SeasonalForecast>((ref) async {
  final location = await ref.watch(homeLocationProvider.future);
  final reports = ref.watch(reportsProvider).asData?.value ?? const [];
  return ref
      .watch(seasonalForecastRepositoryProvider)
      .getForecast(location, now: DateTime.now(), reports: reports);
});
