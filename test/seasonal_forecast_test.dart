import 'dart:convert';

import 'package:arpuro/features/health/data/open_meteo_seasonal_calculator.dart';
import 'package:arpuro/features/health/data/seasonal_forecast_cache.dart';
import 'package:arpuro/features/health/data/seasonal_forecast_repository.dart';
import 'package:arpuro/features/health/domain/seasonal_forecast.dart';
import 'package:arpuro/features/health/domain/seasonal_forecast_repository.dart';
import 'package:arpuro/features/health/widgets/seasonal_forecast_sheet.dart';
import 'package:arpuro/features/home/domain/air_quality.dart';
import 'package:arpuro/features/home/domain/home_location.dart';
import 'package:arpuro/features/report/domain/pollution_report.dart';
import 'package:arpuro/features/report/domain/report_models.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_app.dart';

Map<String, dynamic> _buildHistoricalPayload(DateTime now) {
  final window = seasonalHistoryWindow(now);
  final times = <int>[];
  final pm10 = <double>[];
  final pm25 = <double>[];
  final ozone = <double>[];

  // Gera 10 dias por mês com níveis distintos para validar p95 e médias mensais.
  for (var mIdx = 0; mIdx < window.months.length; mIdx++) {
    final target = window.months[mIdx];
    final basePm25 = switch (mIdx) {
      0 => 10.0, // Boa (~27 IQAr)
      1 => 55.0, // Ruim (~87 IQAr) -> pico!
      2 => 20.0, // Moderada (~46 IQAr)
      _ => 8.0, // Boa (~21 IQAr)
    };
    for (var day = 1; day <= 10; day++) {
      for (var hour = 0; hour < 24; hour++) {
        final local = DateTime.utc(target.year, target.month, day, hour);
        times.add(local.millisecondsSinceEpoch ~/ 1000);
        pm10.add(basePm25 + 4);
        pm25.add(basePm25);
        ozone.add(40.0);
      }
    }
  }

  return {
    'utc_offset_seconds': 0,
    'hourly': {
      'time': times,
      'pm10': pm10,
      'pm2_5': pm25,
      'ozone': ozone,
    },
  };
}

class _ThrowingSeasonalDataSource implements SeasonalForecastDataSource {
  @override
  Future<SeasonalForecast> fetch(
    HomeLocation location, {
    required DateTime now,
  }) async {
    throw Exception('Sem conexão');
  }
}

void main() {
  test(
    'OpenMeteoSeasonalDataSource consulta janela histórica de 1 ano atrás e calcula IQAr mensal real',
    () async {
      final now = DateTime(2026, 11, 30, 12, 0);
      late Uri requestedUri;
      final client = MockClient((request) async {
        requestedUri = request.url;
        return http.Response(jsonEncode(_buildHistoricalPayload(now)), 200);
      });

      final dataSource = OpenMeteoSeasonalDataSource(client: client);
      final forecast = await dataSource.fetch(testLocation, now: now);

      expect(requestedUri.queryParameters['start_date'], '2025-11-01');
      expect(requestedUri.queryParameters['end_date'], '2026-02-28');
      expect(forecast.months.map((m) => m.shortLabel).toList(), [
        'NOV',
        'DEZ',
        'JAN',
        'FEV',
      ]);
      expect(forecast.peakMonth.shortLabel, 'DEZ');
      expect(forecast.peakMonth.band, AirQualityBand.poor);
      expect(forecast.peakMonth.peakIqar, greaterThan(80));
      expect(forecast.isCriticalPeak, isTrue);
    },
  );

  test(
    'CachedSeasonalForecastRepository usa cache quando API falha e combina denúncias reais do Firestore',
    () async {
      SharedPreferences.setMockInitialValues({});
      final now = DateTime(2026, 11, 30, 12, 0);
      const cache = SeasonalForecastCache();
      final onlineRepo = CachedSeasonalForecastRepository(
        OpenMeteoSeasonalDataSource(
          client: MockClient(
            (_) async =>
                http.Response(jsonEncode(_buildHistoricalPayload(now)), 200),
          ),
        ),
        cache: cache,
      );

      final fresh = await onlineRepo.getForecast(testLocation, now: now);
      expect(fresh.isStale, isFalse);

      // Agora a API falha depois de 6h e o cache entra em ação com isStale=true
      // + contagem real das denúncias regionais do Firestore.
      final offlineRepo = CachedSeasonalForecastRepository(
        _ThrowingSeasonalDataSource(),
        cache: cache,
      );
      final reports = [
        PollutionReport(
          id: 'f1',
          category: ReportCategory.queimada,
          createdAt: DateTime(2026, 11, 15, 14, 0),
          latitude: testLocation.latitude,
          longitude: testLocation.longitude,
          geohash: '7p0',
        ),
        PollutionReport(
          id: 'f2',
          category: ReportCategory.queimada,
          createdAt: DateTime(2026, 12, 5, 16, 0),
          latitude: testLocation.latitude,
          longitude: testLocation.longitude,
          geohash: '7p0',
        ),
        PollutionReport(
          id: 'f3',
          category: ReportCategory.queimada,
          createdAt: DateTime(2026, 12, 8, 16, 0),
          latitude: testLocation.latitude,
          longitude: testLocation.longitude,
          geohash: '7p0',
        ),
      ];

      final staleWithReports = await offlineRepo.getForecast(
        testLocation,
        now: now.add(const Duration(hours: 8)),
        reports: reports,
      );

      expect(staleWithReports.isStale, isTrue);
      expect(staleWithReports.totalFireReports, 3);
      expect(staleWithReports.firePeakMonth?.shortLabel, 'DEZ');
      expect(
        staleWithReports.alertDescription,
        contains('67% das queimadas registradas (2 de 3) ocorreram em Dezembro'),
      );
    },
  );

  testWidgets(
    'SeasonalForecastSheet mostra estado de erro real e permite tentar novamente sem dados fixos',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        testApp(
          const Scaffold(body: SeasonalForecastSheet()),
          seasonalDataSource: _ThrowingSeasonalDataSource(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Previsão Sazonal'), findsOneWidget);
      expect(
        find.textContaining('Não foi possível carregar o histórico sazonal'),
        findsOneWidget,
      );
      expect(find.text('Tentar novamente'), findsOneWidget);
      expect(find.textContaining('68%'), findsNothing);
    },
  );
}
