import 'package:arpuro/features/home/presentation/home_screen.dart';
import 'package:arpuro/features/report/domain/pollution_report.dart';
import 'package:arpuro/features/report/domain/report_models.dart';
import 'package:arpuro/features/water/data/open_meteo_water_weather.dart';
import 'package:arpuro/features/water/domain/water_attention.dart';
import 'package:arpuro/features/water/presentation/water_providers.dart';
import 'package:arpuro/features/water/widgets/water_attention_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_app.dart';

final _now = DateTime(2026, 12, 1, 12);

PollutionReport _sewage(String id, double latOffset, {int votes = 0}) =>
    PollutionReport(
      id: id,
      category: ReportCategory.aguaEsgoto,
      createdAt: _now.subtract(const Duration(days: 1)),
      latitude: testLocation.latitude + latOffset,
      longitude: testLocation.longitude,
      geohash: '',
      resolutionVotes: votes,
    );

WaterAttention _evaluate(List<PollutionReport> reports, [WaterWeather? w]) =>
    WaterAttention.evaluate(
      reports: reports,
      latitude: testLocation.latitude,
      longitude: testLocation.longitude,
      now: _now,
      weather: w,
    );

void main() {
  group('Indicador de atenção com a água', () {
    test('sem esgoto por perto e sem chuva fica sem alertas', () {
      final result = _evaluate(
        [_sewage('longe', 0.05)], // ~5,5 km
        const WaterWeather(rainLast24hMm: 5, hotDaysInRow: 1),
      );
      expect(result.level, WaterAttentionLevel.normal);
      expect(result.reasons, isEmpty);
      expect(result.nearbySewageReports, 0);
    });

    test('um foco de esgoto a até 2 km pede atenção', () {
      final result = _evaluate([
        _sewage('perto', 0.005), // ~550 m
        _sewage('resolvido', 0.004, votes: 3), // fora do mapa
      ]);
      expect(result.level, WaterAttentionLevel.attention);
      expect(result.nearbySewageReports, 1);
      expect(result.reasons.single, contains('1 foco de água/esgoto'));
      expect(result.weather, isNull);
    });

    test('esgoto + chuva forte + calor viram cuidado redobrado', () {
      final result = _evaluate([
        _sewage('a', 0.003),
        _sewage('b', 0.006),
        _sewage('c', 0.009),
      ], const WaterWeather(rainLast24hMm: 62, hotDaysInRow: 4));
      expect(result.level, WaterAttentionLevel.high);
      expect(result.reasons, hasLength(3));
      expect(result.reasons[1], contains('62 mm'));
      expect(result.reasons[2], contains('cianobactérias'));
    });

    test('só chuva moderada já pede atenção', () {
      final result = _evaluate(
        const [],
        const WaterWeather(rainLast24hMm: 25, hotDaysInRow: 0),
      );
      expect(result.level, WaterAttentionLevel.attention);
    });
  });

  test('lê chuva das últimas 24 h e dias quentes seguidos do Open-Meteo', () {
    final nowSec = _now.millisecondsSinceEpoch ~/ 1000;
    final json = {
      'hourly': {
        'time': [
          nowSec - 30 * 3600, // fora da janela de 24 h
          nowSec - 20 * 3600,
          nowSec - 2 * 3600,
          nowSec + 3600, // futuro
        ],
        'precipitation': [40, 10.5, 4.5, 99],
      },
      'daily': {
        'temperature_2m_max': [28.0, 31.2, 32.0, 30.0],
      },
    };
    final weather = parseWaterWeather(json, now: _now);
    expect(weather.rainLast24hMm, 15);
    expect(weather.hotDaysInRow, 3);
    expect(() => parseWaterWeather('x', now: _now), throwsFormatException);
  });

  testWidgets('Aba Saúde mostra o card da água e abre as orientações', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final reports = FakeReportRepository([
      PollutionReport(
        id: 'esgoto-perto',
        category: ReportCategory.aguaEsgoto,
        createdAt: DateTime.now().subtract(const Duration(hours: 3)),
        latitude: testLocation.latitude + 0.004,
        longitude: testLocation.longitude,
        geohash: '',
      ),
    ]);
    await tester.pumpWidget(testApp(const HomeScreen(), reports: reports));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saúde'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byType(WaterAttentionCard));
    expect(find.text('Água da torneira'), findsOneWidget);
    expect(find.text('Atenção'), findsOneWidget);
    expect(
      find.text('1 foco de água/esgoto notificado a até 2 km.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Ver orientações'));
    await tester.pumpAndSettle();
    expect(find.text('Água segura'), findsOneWidget);
    expect(find.textContaining('Decreto nº 5.440/2005'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sem clima, o card avisa e segue só com as denúncias', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          waterAttentionProvider.overrideWithValue(
            AsyncData(_evaluate(const [])),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) =>
                  WaterAttentionCard(state: ref.watch(waterAttentionProvider)),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Sem alertas'), findsOneWidget);
    expect(
      find.text('Clima indisponível agora: avaliado só com as denúncias.'),
      findsOneWidget,
    );
  });
}
