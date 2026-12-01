import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/geo_distance.dart';
import '../domain/air_quality.dart';
import '../domain/home_location.dart';
import 'air_quality_json.dart';

/// Guarda o último índice recebido para exibir quando a API não responde.
class AirQualityCache {
  static const _key = 'air_quality_last_reading';
  static const _metaKey = 'air_quality_last_reading_meta';
  static const double _maxRegionDistanceMeters = 30000;

  const AirQualityCache();

  Future<void> save(
    HomeAirQuality reading, {
    HomeLocation? location,
    DateTime? savedAt,
  }) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        _key,
        jsonEncode(homeAirQualityToJson(reading)),
      );
      final timestamp = (savedAt ?? DateTime.now()).toUtc();
      await preferences.setString(
        _metaKey,
        jsonEncode({
          'savedAt': timestamp.toIso8601String(),
          if (location != null) 'lat': location.latitude,
          if (location != null) 'lng': location.longitude,
        }),
      );
    } catch (_) {
      // Sem cache disponível; a próxima leitura tenta salvar de novo.
    }
  }

  /// Distância máxima entre o local salvo e o atual para reaproveitar uma
  /// leitura ainda válida. As consultas já arredondam a posição em ~1 km.
  static const double _maxFreshDistanceMeters = 1500;

  /// Leitura salva ainda dentro da validade [maxAge] e do mesmo local, para
  /// a Home abrir sem gastar dados. Devolve `null` se não houver leitura
  /// válida; nesse caso o app consulta a API de novo.
  Future<HomeAirQuality?> loadFresh({
    required HomeLocation location,
    required Duration maxAge,
    DateTime? now,
  }) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(_key);
      final rawMeta = preferences.getString(_metaKey);
      if (raw == null || rawMeta == null) return null;

      final meta = jsonDecode(rawMeta);
      if (meta is! Map<String, dynamic>) return null;
      final savedAtRaw = meta['savedAt'];
      final savedAt = savedAtRaw is String
          ? DateTime.tryParse(savedAtRaw)
          : null;
      final savedLat = (meta['lat'] as num?)?.toDouble();
      final savedLng = (meta['lng'] as num?)?.toDouble();
      if (savedAt == null || savedLat == null || savedLng == null) return null;

      final age = (now ?? DateTime.now()).toUtc().difference(savedAt);
      if (age.isNegative || age >= maxAge) return null;

      final distance = distanceBetweenMeters(
        savedLat,
        savedLng,
        location.latitude,
        location.longitude,
      );
      if (distance > _maxFreshDistanceMeters) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return parseHomeAirQuality(decoded, location.label);
    } catch (_) {
      return null;
    }
  }

  Future<HomeAirQuality?> load({
    HomeLocation? currentLocation,
    DateTime? now,
  }) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(_key);
      if (raw == null) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;

      final label = _resolveStaleLabel(
        preferences.getString(_metaKey),
        currentLocation: currentLocation,
        now: now ?? DateTime.now(),
      );
      return parseHomeAirQuality(decoded, label);
    } catch (_) {
      return null;
    }
  }

  String _resolveStaleLabel(
    String? rawMeta, {
    required HomeLocation? currentLocation,
    required DateTime now,
  }) {
    if (rawMeta == null) return 'Último índice salvo';
    try {
      final meta = jsonDecode(rawMeta);
      if (meta is! Map<String, dynamic>) return 'Último índice salvo';

      final savedLat = (meta['lat'] as num?)?.toDouble();
      final savedLng = (meta['lng'] as num?)?.toDouble();
      if (currentLocation != null && savedLat != null && savedLng != null) {
        final distance = distanceBetweenMeters(
          savedLat,
          savedLng,
          currentLocation.latitude,
          currentLocation.longitude,
        );
        if (distance > _maxRegionDistanceMeters) {
          return 'Último índice salvo (outra região)';
        }
      }

      final savedAtRaw = meta['savedAt'];
      final savedAt = savedAtRaw is String
          ? DateTime.tryParse(savedAtRaw)
          : null;
      if (savedAt != null) {
        final days = now.toUtc().difference(savedAt).inDays;
        if (days >= 1) {
          return days == 1
              ? 'Último índice salvo (há 1 dia)'
              : 'Último índice salvo (há $days dias)';
        }
      }
    } catch (_) {}
    return 'Último índice salvo';
  }
}
