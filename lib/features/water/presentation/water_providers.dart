import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home/presentation/home_providers.dart';
import '../../report/presentation/report_providers.dart';
import '../data/open_meteo_water_weather.dart';
import '../domain/water_attention.dart';

final waterWeatherDataSourceProvider = Provider<WaterWeatherDataSource>(
  (ref) =>
      OpenMeteoWaterWeatherDataSource(ref.watch(airQualityHttpClientProvider)),
);

/// Clima recente do local monitorado. Se falhar, o indicador segue só com
/// as denúncias da comunidade.
final waterWeatherProvider = FutureProvider<WaterWeather?>((ref) async {
  final location = await ref.watch(monitoredLocationProvider.future);
  try {
    return await ref
        .watch(waterWeatherDataSourceProvider)
        .fetch(
          latitude: location.latitude,
          longitude: location.longitude,
          now: DateTime.now(),
        );
  } catch (_) {
    return null;
  }
});

/// Indicador de atenção com a água para o local monitorado (Home/Saúde).
final waterAttentionProvider = Provider<AsyncValue<WaterAttention>>((ref) {
  final locationAsync = ref.watch(monitoredLocationProvider);
  final weatherAsync = ref.watch(waterWeatherProvider);
  final reports = ref.watch(reportsProvider).asData?.value ?? const [];

  final location = locationAsync.asData?.value;
  if (location == null) {
    return locationAsync.hasError
        ? AsyncError(locationAsync.error!, locationAsync.stackTrace!)
        : const AsyncLoading();
  }
  if (weatherAsync.isLoading && !weatherAsync.hasValue) {
    return const AsyncLoading();
  }
  return AsyncData(
    WaterAttention.evaluate(
      reports: reports,
      latitude: location.latitude,
      longitude: location.longitude,
      now: DateTime.now(),
      weather: weatherAsync.asData?.value,
    ),
  );
});
