import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home/domain/air_quality.dart';
import '../../home/presentation/home_providers.dart';
import '../../report/presentation/report_providers.dart';
import '../data/health_history_repository.dart';
import '../data/seasonal_forecast_cache.dart';
import '../data/seasonal_forecast_repository.dart';
import '../domain/breathing_status.dart';
import '../domain/daily_health_entry.dart';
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
/// anterior para o GPS atual ou favorito ativo) com as ocorrências do Firestore.
final seasonalForecastProvider = FutureProvider<SeasonalForecast>((ref) async {
  final location = await ref.watch(monitoredLocationProvider.future);
  final reports = ref.watch(reportsProvider).asData?.value ?? const [];
  return ref
      .watch(seasonalForecastRepositoryProvider)
      .getForecast(location, now: DateTime.now(), reports: reports);
});

final healthHistoryRepositoryProvider = Provider<HealthHistoryRepository>(
  (ref) => const LocalHealthHistoryRepository(),
);

class HealthHistoryNotifier extends AsyncNotifier<List<DailyHealthEntry>> {
  HealthHistoryRepository get _repository =>
      ref.read(healthHistoryRepositoryProvider);

  @override
  Future<List<DailyHealthEntry>> build() async {
    try {
      return await _repository.loadEntries();
    } catch (_) {
      return const [];
    }
  }

  Future<void> recordReading(HomeAirQuality reading) async {
    if (reading.isStale) return;
    final updated = await _repository.recordAirQuality(
      date: reading.observedAt.toLocal(),
      iqar: reading.index,
      dominantPollutant: reading.dominantPollutant,
      locationLabel: reading.locationLabel,
    );
    state = AsyncData(updated);
  }

  Future<void> recordSymptom(BreathingStatus status) async {
    final updated = await _repository.recordSymptom(
      date: DateTime.now(),
      status: status,
    );
    state = AsyncData(updated);
  }
}

final healthHistoryProvider =
    AsyncNotifierProvider<HealthHistoryNotifier, List<DailyHealthEntry>>(
      HealthHistoryNotifier.new,
    );

/// Mantém o histórico diário sincronizado sempre que uma leitura fresca chega.
final healthHistoryRecorderProvider = Provider<void>((ref) {
  final reading = ref.watch(homeAirQualityProvider).asData?.value;
  if (reading == null || reading.isStale) return;
  unawaited(ref.read(healthHistoryProvider.notifier).recordReading(reading));
});
