import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/water_attention.dart';

/// Chuva das últimas 24 h e máximas dos últimos dias pela Open-Meteo
/// (gratuita, sem chave, mesma fonte do vento e da qualidade do ar).
class OpenMeteoWaterWeatherDataSource implements WaterWeatherDataSource {
  static const _endpoint = 'https://api.open-meteo.com/v1/forecast';
  static const _timeout = Duration(seconds: 10);

  final http.Client _client;

  OpenMeteoWaterWeatherDataSource(this._client);

  @override
  Future<WaterWeather> fetch({
    required double latitude,
    required double longitude,
    required DateTime now,
  }) async {
    final uri = Uri.parse(_endpoint).replace(
      queryParameters: {
        // Duas casas (~1 km): não expõe a posição exata a terceiros (RNF02).
        'latitude': latitude.toStringAsFixed(2),
        'longitude': longitude.toStringAsFixed(2),
        'hourly': 'precipitation',
        'daily': 'temperature_2m_max',
        'past_days': '3',
        'forecast_days': '1',
        'timezone': 'auto',
        'timeformat': 'unixtime',
      },
    );
    final response = await _client.get(uri).timeout(_timeout);
    if (response.statusCode != 200) {
      throw http.ClientException('Open-Meteo respondeu ${response.statusCode}');
    }
    return parseWaterWeather(jsonDecode(response.body), now: now);
  }
}

/// Soma a chuva das 24 h anteriores a [now] e conta os dias quentes
/// seguidos até hoje (a máxima de hoje é a prevista).
WaterWeather parseWaterWeather(Object? json, {required DateTime now}) {
  if (json is! Map) {
    throw const FormatException('Resposta de clima inválida da Open-Meteo');
  }
  final hourly = json['hourly'];
  final daily = json['daily'];
  if (hourly is! Map || daily is! Map) {
    throw const FormatException('Resposta de clima sem hourly/daily');
  }

  final times = hourly['time'];
  final rain = hourly['precipitation'];
  var rainSum = 0.0;
  if (times is List && rain is List) {
    final end = now.millisecondsSinceEpoch ~/ 1000;
    final start = end - 24 * 3600;
    for (var i = 0; i < times.length && i < rain.length; i++) {
      final t = times[i];
      final mm = rain[i];
      if (t is num && mm is num && t > start && t <= end) {
        rainSum += mm.toDouble();
      }
    }
  }

  final maxima = daily['temperature_2m_max'];
  var hotDays = 0;
  if (maxima is List) {
    for (var i = maxima.length - 1; i >= 0; i--) {
      final value = maxima[i];
      if (value is num && value >= WaterWeather.hotDayCelsius) {
        hotDays++;
      } else {
        break;
      }
    }
  }

  return WaterWeather(rainLast24hMm: rainSum, hotDaysInRow: hotDays);
}
