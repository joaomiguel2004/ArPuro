import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../home/domain/home_location.dart';
import '../../report/domain/pollution_report.dart';
import '../domain/seasonal_forecast.dart';
import '../domain/seasonal_forecast_repository.dart';
import 'open_meteo_seasonal_calculator.dart';
import 'seasonal_forecast_cache.dart';

class OpenMeteoSeasonalDataSource implements SeasonalForecastDataSource {
  static const requestTimeout = Duration(seconds: 10);
  static const _endpoint = 'https://air-quality-api.open-meteo.com/v1/air-quality';

  final http.Client client;

  const OpenMeteoSeasonalDataSource({required this.client});

  @override
  Future<SeasonalForecast> fetch(
    HomeLocation location, {
    required DateTime now,
  }) async {
    final window = seasonalHistoryWindow(now);
    // RNF02: arredonda coordenadas para ~1 km para preservar privacidade em API pública.
    final uri = Uri.parse(_endpoint).replace(
      queryParameters: {
        'latitude': location.latitude.toStringAsFixed(2),
        'longitude': location.longitude.toStringAsFixed(2),
        'hourly': 'pm10,pm2_5,ozone',
        'start_date': formatOpenMeteoDate(window.start),
        'end_date': formatOpenMeteoDate(window.end),
        'timezone': 'auto',
        'timeformat': 'unixtime',
      },
    );

    final response = await client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(requestTimeout);
    if (response.statusCode != 200) {
      throw StateError(
        'O Open-Meteo respondeu com HTTP ${response.statusCode}.',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Resposta histórica inválida do Open-Meteo.');
    }

    return buildSeasonalForecastFromOpenMeteo(
      decoded,
      location: location,
      now: now,
    );
  }
}

class CachedSeasonalForecastRepository implements SeasonalForecastRepository {
  static const _freshDuration = Duration(hours: 6);

  final SeasonalForecastDataSource _dataSource;
  final SeasonalForecastCache? _cache;
  final Duration requestTimeout;

  const CachedSeasonalForecastRepository(
    this._dataSource, {
    this._cache,
    this.requestTimeout = OpenMeteoSeasonalDataSource.requestTimeout,
  });

  @override
  Future<SeasonalForecast> getForecast(
    HomeLocation location, {
    required DateTime now,
    List<PollutionReport> reports = const [],
  }) async {
    final cached = await _cache?.load(location: location, now: now);
    if (cached != null && now.toUtc().difference(cached.updatedAt) < _freshDuration) {
      return cached.withCommunityReports(
        reports,
        centerLatitude: location.latitude,
        centerLongitude: location.longitude,
      );
    }

    try {
      final fresh = await _dataSource
          .fetch(location, now: now)
          .timeout(requestTimeout);
      await _cache?.save(fresh, location);
      return fresh.withCommunityReports(
        reports,
        centerLatitude: location.latitude,
        centerLongitude: location.longitude,
      );
    } catch (_) {
      if (cached == null) rethrow;
      return cached
          .copyWith(isStale: true)
          .withCommunityReports(
            reports,
            centerLatitude: location.latitude,
            centerLongitude: location.longitude,
          );
    }
  }
}
