import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../favorites/presentation/favorites_providers.dart';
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

/// Posição monitorada pela Home e pelo Guia de Saúde: segue o favorito ativo
/// quando selecionado, ou o GPS atual do aparelho por padrão.
final monitoredLocationProvider = FutureProvider<HomeLocation>((ref) async {
  final selected = ref.watch(selectedFavoritePlaceProvider);
  if (selected != null) {
    return HomeLocation(
      latitude: selected.latitude,
      longitude: selected.longitude,
      isLastKnown: false,
      positionTime: null,
      customLabel: selected.name,
    );
  }
  return ref.watch(homeLocationProvider.future);
});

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

/// Pedido de atualização manual da Home. Quando marcado, a próxima leitura
/// ignora a validade do cache e vai à rede; é consumido em seguida.
class AirQualityRefreshRequest {
  bool _force = false;

  void requestForceRefresh() => _force = true;

  bool consume() {
    final force = _force;
    _force = false;
    return force;
  }
}

final airQualityRefreshRequestProvider = Provider<AirQualityRefreshRequest>(
  (ref) => AirQualityRefreshRequest(),
);

final homeAirQualityProvider = FutureProvider<HomeAirQuality>((ref) async {
  final location = await ref.watch(monitoredLocationProvider.future);
  final forceRefresh = ref.read(airQualityRefreshRequestProvider).consume();
  return ref.watch(getCurrentAirQualityProvider)(
    location,
    forceRefresh: forceRefresh,
  );
});

final riskAlertServiceProvider = Provider<RiskAlertService>(
  (ref) => LocalRiskAlertService(),
);

/// Monitora a leitura atual do IQAr e dispara notificação local quando o risco
/// atingir o nível escolhido no Perfil e as notificações estiverem ativadas
/// (RF12 + alertas personalizados de piora).
final riskAlertMonitorProvider = Provider<void>((ref) {
  final settings = ref.watch(appSettingsProvider).asData?.value;
  final reading = ref.watch(homeAirQualityProvider).asData?.value;

  if (settings == null || !settings.notificationsEnabled || reading == null) {
    return;
  }
  if (!shouldTriggerRiskAlert(reading, minRisk: settings.alertMinRisk)) return;

  unawaited(
    ref
        .read(riskAlertServiceProvider)
        .notifyIfRiskAtLeast(reading, minRisk: settings.alertMinRisk),
  );
});
