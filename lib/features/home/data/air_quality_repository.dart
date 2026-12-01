import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/air_quality.dart';
import '../domain/air_quality_repository.dart';
import '../domain/home_location.dart';
import 'air_quality_cache.dart';
import 'air_quality_json.dart';
import 'open_meteo_iqar_calculator.dart';

abstract interface class AirQualityDataSource {
  Future<HomeAirQuality> fetch(HomeLocation location);
}

/// Consulta o serviço público do Open-Meteo diretamente do app.
class OpenMeteoAirQualityDataSource implements AirQualityDataSource {
  static const requestTimeout = Duration(seconds: 10);
  static const _endpoint =
      'https://air-quality-api.open-meteo.com/v1/air-quality';

  final http.Client client;

  const OpenMeteoAirQualityDataSource({required this.client});

  @override
  Future<HomeAirQuality> fetch(HomeLocation location) async {
    // RNF02: arredonda coordenadas para ~1 km para não expor endereço exato
    // em requisições diretas ao serviço público de clima.
    final uri = Uri.parse(_endpoint).replace(
      queryParameters: {
        'latitude': location.latitude.toStringAsFixed(2),
        'longitude': location.longitude.toStringAsFixed(2),
        'hourly':
            'pm10,pm2_5,carbon_monoxide,nitrogen_dioxide,sulphur_dioxide,ozone',
        'past_days': '2',
        'forecast_days': '2',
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
      throw const FormatException('Resposta inválida do Open-Meteo.');
    }
    return parseHomeAirQuality(calculateOpenMeteoIqar(decoded), location.label);
  }
}

class CachedAirQualityRepository implements AirQualityRepository {
  final AirQualityDataSource _dataSource;
  final AirQualityCache? _cache;
  final Duration requestTimeout;

  /// Validade da leitura salva. O Open-Meteo atualiza os dados de hora em
  /// hora, então dentro desse prazo a Home reaproveita o cache sem rede.
  final Duration freshFor;

  static const defaultFreshFor = Duration(minutes: 30);

  const CachedAirQualityRepository(
    this._dataSource, {
    this._cache,
    this.requestTimeout = OpenMeteoAirQualityDataSource.requestTimeout,
    this.freshFor = defaultFreshFor,
  });

  /// Estratégia de cache com validade temporal:
  /// 1. leitura salva do mesmo local há menos de [freshFor] é usada direto,
  ///    sem rede (a não ser que [forceRefresh] peça uma consulta nova);
  /// 2. senão consulta o Open-Meteo e guarda o resultado com data e local;
  /// 3. se a rede falhar ou passar de 10 s, mostra o último resultado salvo
  ///    marcado como desatualizado.
  @override
  Future<HomeAirQuality> getCurrent(
    HomeLocation location, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final fresh = await _cache?.loadFresh(
        location: location,
        maxAge: freshFor,
      );
      if (fresh != null) return fresh;
    }
    try {
      final reading = await _dataSource.fetch(location).timeout(requestTimeout);
      await _cache?.save(reading, location: location);
      return reading;
    } catch (_) {
      final cached = await _cache?.load(currentLocation: location);
      if (cached == null) rethrow;
      return cached.copyWith(isStale: true);
    }
  }
}
