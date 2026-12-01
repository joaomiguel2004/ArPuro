import 'dart:async';

import 'package:arpuro/features/home/data/air_quality_cache.dart';
import 'package:arpuro/features/home/data/air_quality_repository.dart';
import 'package:arpuro/features/home/data/open_meteo_iqar_calculator.dart';
import 'package:arpuro/features/home/domain/air_quality.dart';
import 'package:arpuro/features/home/domain/home_location.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_app.dart';

class _HangingDataSource implements AirQualityDataSource {
  @override
  Future<HomeAirQuality> fetch(HomeLocation location) =>
      Completer<HomeAirQuality>().future;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'Salva o índice e usa o cache marcado como desatualizado se a API falhar',
    () async {
      final source = FakeAirQualityDataSource(reading: fakeReading(index: 42));
      final repository = CachedAirQualityRepository(
        source,
        cache: const AirQualityCache(),
      );

      final online = await repository.getCurrent(testLocation);
      expect(online.index, 42);
      expect(online.isStale, isFalse);
      expect(online.updatedAt, fakeReading(index: 42).updatedAt);

      // Atualização manual ignora a validade e cai no cache se a rede falhar.
      source.error = Exception('sem internet');
      final offline = await repository.getCurrent(
        testLocation,
        forceRefresh: true,
      );
      expect(offline.index, 42);
      expect(offline.isStale, isTrue);
      expect(offline.locationLabel, 'Último índice salvo');
      expect(offline.updatedAt, fakeReading(index: 42).updatedAt);
      expect(offline.risk, RespiratoryRisk.low);
      expect(offline.recommendations, hasLength(2));
    },
  );

  test('Sem cache, o erro da API é repassado', () async {
    final repository = CachedAirQualityRepository(
      FakeAirQualityDataSource(error: Exception('sem internet')),
      cache: const AirQualityCache(),
    );
    expect(repository.getCurrent(testLocation), throwsException);
  });

  test('Timeout de 10 s cai para o cache', () async {
    await const AirQualityCache().save(fakeReading(index: 77));
    expect(
      OpenMeteoAirQualityDataSource.requestTimeout,
      const Duration(seconds: 10),
    );
    final repository = CachedAirQualityRepository(
      _HangingDataSource(),
      cache: const AirQualityCache(),
      requestTimeout: const Duration(milliseconds: 50),
    );
    final result = await repository
        .getCurrent(testLocation)
        .timeout(const Duration(seconds: 5));
    expect(result.index, 77);
    expect(result.isStale, isTrue);
    expect(result.locationLabel, 'Último índice salvo');
  });

  test('Calcula o IQAr a partir de amostras horárias do Open-Meteo', () {
    final nowUtc = DateTime.now().toUtc();
    final currentHour = DateTime.utc(
      nowUtc.year,
      nowUtc.month,
      nowUtc.day,
      nowUtc.hour,
    );
    final times = <int>[];
    final pm10 = <double>[];
    final pm25 = <double>[];
    final empty = <double?>[];
    for (var offset = -30; offset <= 12; offset++) {
      final sampleTime = currentHour.add(Duration(hours: offset));
      times.add(sampleTime.millisecondsSinceEpoch ~/ 1000);
      pm10.add(20);
      pm25.add(10);
      empty.add(null);
    }

    final result = calculateOpenMeteoIqar({
      'utc_offset_seconds': 0,
      'hourly': {
        'time': times,
        'pm10': pm10,
        'pm2_5': pm25,
        'carbon_monoxide': empty,
        'nitrogen_dioxide': empty,
        'sulphur_dioxide': empty,
        'ozone': empty,
      },
    });

    expect(result['index'], inInclusiveRange(0, 40));
    expect(result['band'], AirQualityBand.good.name);
    expect(result['risk'], RespiratoryRisk.low.name);
    expect(result['dominantPollutant'], 'MP2,5');
    expect(DateTime.tryParse(result['updatedAt'] as String), isNotNull);
    expect(
      result['bandDescription'],
      'Ar limpo hoje. Seguro para todos os grupos sensíveis.',
    );
    final forecast = result['forecast'] as List<Map<String, dynamic>>;
    expect(forecast, hasLength(4));
    final timesInForecast = forecast.map((p) => p['time']).toSet();
    expect(timesInForecast, hasLength(4));
  });

  test('Previsão não duplica última hora quando horizonte termina antes', () {
    final nowUtc = DateTime.now().toUtc();
    final currentHour = DateTime.utc(
      nowUtc.year,
      nowUtc.month,
      nowUtc.day,
      nowUtc.hour,
    );
    final times = <int>[];
    final pm10 = <double>[];
    final empty = <double?>[];
    for (var offset = -30; offset <= 4; offset++) {
      final sampleTime = currentHour.add(Duration(hours: offset));
      times.add(sampleTime.millisecondsSinceEpoch ~/ 1000);
      pm10.add(20);
      empty.add(null);
    }

    final result = calculateOpenMeteoIqar({
      'utc_offset_seconds': 0,
      'hourly': {
        'time': times,
        'pm10': pm10,
        'pm2_5': empty,
        'carbon_monoxide': empty,
        'nitrogen_dioxide': empty,
        'sulphur_dioxide': empty,
        'ozone': empty,
      },
    });

    final forecast = result['forecast'] as List<Map<String, dynamic>>;
    expect(forecast, hasLength(1));
  });
}
