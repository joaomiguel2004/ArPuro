import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/geo_distance.dart';
import '../../home/domain/air_quality.dart';
import '../../home/domain/home_location.dart';
import '../domain/seasonal_forecast.dart';

/// Cache local da série histórica sazonal para funcionar offline sem reinventar
/// valores fixos.
class SeasonalForecastCache {
  static const _key = 'seasonal_forecast_cache_v1';
  static const _maxCacheDistanceMeters = 15000.0;

  const SeasonalForecastCache();

  Future<void> save(SeasonalForecast forecast, HomeLocation location) async {
    final preferences = await SharedPreferences.getInstance();
    final first = forecast.months.first;
    final payload = {
      'latitude': location.latitude,
      'longitude': location.longitude,
      'startMonthKey': '${first.referenceYear}-${first.month}',
      'locationLabel': forecast.locationLabel,
      'updatedAt': forecast.updatedAt.toIso8601String(),
      'sourceLabel': forecast.sourceLabel,
      'months': [
        for (final item in forecast.months)
          {
            'month': item.month,
            'referenceYear': item.referenceYear,
            'averageIqar': item.averageIqar,
            'peakIqar': item.peakIqar,
            'band': item.band.name,
            'dominantPollutant': item.dominantPollutant,
            'relativeFill': item.relativeFill,
          },
      ],
    };
    await preferences.setString(_key, jsonEncode(payload));
  }

  Future<SeasonalForecast?> load({
    required HomeLocation location,
    required DateTime now,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_key);
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final lat = (decoded['latitude'] as num).toDouble();
      final lng = (decoded['longitude'] as num).toDouble();
      if (distanceBetweenMeters(
            location.latitude,
            location.longitude,
            lat,
            lng,
          ) >
          _maxCacheDistanceMeters) {
        return null;
      }

      final expectedKey = '${now.year - 1}-${now.month}';
      if (decoded['startMonthKey'] != expectedKey) return null;

      final monthsRaw = decoded['months'] as List<dynamic>;
      final months = [
        for (final entry in monthsRaw)
          SeasonalMonthPoint(
            month: (entry['month'] as num).toInt(),
            referenceYear: (entry['referenceYear'] as num).toInt(),
            averageIqar: (entry['averageIqar'] as num).toInt(),
            peakIqar: (entry['peakIqar'] as num).toInt(),
            band: AirQualityBand.fromApi(entry['band'] as String),
            dominantPollutant: entry['dominantPollutant'] as String,
            relativeFill: (entry['relativeFill'] as num).toDouble(),
          ),
      ];
      if (months.isEmpty) return null;

      return SeasonalForecast(
        locationLabel: location.label,
        months: months,
        updatedAt: DateTime.parse(decoded['updatedAt'] as String),
        isStale: false,
        sourceLabel: decoded['sourceLabel'] as String,
      );
    } catch (_) {
      return null;
    }
  }
}
