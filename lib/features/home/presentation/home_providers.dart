import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../profile/presentation/settings_providers.dart';
import '../data/air_quality_cache.dart';
import '../data/air_quality_repository.dart';
import '../data/home_location_service.dart';
import '../data/local_risk_alert_service.dart';
import '../domain/air_quality.dart';
import '../domain/air_quality_repository.dart';
import '../domain/get_current_air_quality.dart';
import '../domain/home_location.dart';
import '../domain/risk_alert_service.dart';

final homeLocationServiceProvider = Provider<HomeLocationRepository>(
  (ref) => const HomeLocationService(),
);

final homeLocationProvider = FutureProvider<HomeLocation>(
  (ref) => ref.watch(homeLocationServiceProvider).getLocation(),
);

final airQualityHttpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final airQualityDataSourceProvider = Provider<AirQualityDataSource>(
  (ref) => OpenMeteoAirQualityDataSource(
    client: ref.watch(airQualityHttpClientProvider),
  ),
);

final airQualityCacheProvider = Provider<AirQualityCache>(
  (ref) => const AirQualityCache(),
);

final airQualityRepositoryProvider = Provider<AirQualityRepository>(
  (ref) => CachedAirQualityRepository(
    ref.watch(airQualityDataSourceProvider),
    cache: ref.watch(airQualityCacheProvider),
  ),
);

final getCurrentAirQualityProvider = Provider<GetCurrentAirQuality>(
  (ref) => GetCurrentAirQuality(ref.watch(airQualityRepositoryProvider)),
);

final homeAirQualityProvider = FutureProvider<HomeAirQuality>((ref) async {
  final location = await ref.watch(homeLocationProvider.future);
  return ref.watch(getCurrentAirQualityProvider)(location);
});

final riskAlertServiceProvider = Provider<RiskAlertService>(
  (ref) => LocalRiskAlertService(),
);

/// Monitora a leitura atual do IQAr e dispara notificação local quando o risco
/// atingir nível crítico e as notificações estiverem ativadas no Perfil (RF12).
final riskAlertMonitorProvider = Provider<void>((ref) {
  final settings = ref.watch(appSettingsProvider).asData?.value;
  final reading = ref.watch(homeAirQualityProvider).asData?.value;

  if (settings == null || !settings.notificationsEnabled || reading == null) {
    return;
  }
  if (!shouldTriggerCriticalAlert(reading)) return;

  unawaited(ref.read(riskAlertServiceProvider).notifyIfCritical(reading));
});
