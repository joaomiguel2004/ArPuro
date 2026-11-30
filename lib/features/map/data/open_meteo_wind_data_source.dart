import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/wind.dart';

/// Vento atual pela API gratuita da Open-Meteo (sem chave, licença
/// CC BY 4.0, mesma fonte já usada para a qualidade do ar).
class OpenMeteoWindDataSource implements WindDataSource {
  static const _endpoint = 'https://api.open-meteo.com/v1/forecast';
  static const _timeout = Duration(seconds: 8);

  final http.Client _client;

  OpenMeteoWindDataSource(this._client);

  @override
  Future<WindReading> fetchCurrent({
    required double latitude,
    required double longitude,
  }) async {
    final uri = Uri.parse(_endpoint).replace(
      queryParameters: {
        // Duas casas (~1 km) bastam para o vento e não expõem a posição
        // exata do usuário a terceiros (RNF02).
        'latitude': latitude.toStringAsFixed(2),
        'longitude': longitude.toStringAsFixed(2),
        'current': 'wind_speed_10m,wind_direction_10m',
        'wind_speed_unit': 'kmh',
        'timezone': 'auto',
      },
    );
    final response = await _client.get(uri).timeout(_timeout);
    if (response.statusCode != 200) {
      throw http.ClientException('Open-Meteo respondeu ${response.statusCode}');
    }
    return parseOpenMeteoWind(jsonDecode(response.body));
  }
}

/// Lê o bloco `current` da resposta da Open-Meteo.
WindReading parseOpenMeteoWind(Object? json) {
  if (json is Map) {
    final current = json['current'];
    if (current is Map) {
      final speed = current['wind_speed_10m'];
      final direction = current['wind_direction_10m'];
      final time = current['time'];
      if (speed is num && direction is num) {
        return WindReading(
          speedKmh: speed.toDouble(),
          fromDegrees: direction.toDouble(),
          observedAt: time is String
              ? DateTime.tryParse(time) ?? DateTime.now()
              : DateTime.now(),
        );
      }
    }
  }
  throw const FormatException('Resposta de vento inválida da Open-Meteo');
}
