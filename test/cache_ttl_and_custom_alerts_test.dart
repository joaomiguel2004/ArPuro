import 'package:arpuro/features/home/data/air_quality_cache.dart';
import 'package:arpuro/features/home/data/air_quality_repository.dart';
import 'package:arpuro/features/home/domain/air_quality.dart';
import 'package:arpuro/features/home/domain/home_location.dart';
import 'package:arpuro/features/home/domain/risk_alert_service.dart';
import 'package:arpuro/features/home/presentation/home_providers.dart';
import 'package:arpuro/features/profile/data/settings_repository.dart';
import 'package:arpuro/features/profile/domain/app_settings.dart';
import 'package:arpuro/features/profile/presentation/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_app.dart';

const _farAway = HomeLocation(
  latitude: -23.55,
  longitude: -46.63,
  isLastKnown: false,
  positionTime: null,
);

void main() {
  group('Cache com validade temporal', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('dentro da validade e no mesmo local usa o cache sem rede', () async {
      final source = FakeAirQualityDataSource(reading: fakeReading(index: 30));
      final repository = CachedAirQualityRepository(
        source,
        cache: const AirQualityCache(),
      );

      await repository.getCurrent(testLocation);
      expect(source.calls, 1);

      source.reading = fakeReading(index: 99);
      final cached = await repository.getCurrent(testLocation);
      expect(source.calls, 1, reason: 'leitura válida não vai à rede');
      expect(cached.index, 30);
      expect(cached.isStale, isFalse);

      // Puxar para atualizar ignora a validade.
      final forced = await repository.getCurrent(
        testLocation,
        forceRefresh: true,
      );
      expect(source.calls, 2);
      expect(forced.index, 99);
    });

    test('leitura vencida ou de outro local consulta a API de novo', () async {
      final now = DateTime.now();
      await const AirQualityCache().save(
        fakeReading(index: 40),
        location: testLocation,
        savedAt: now.subtract(const Duration(minutes: 31)),
      );
      final source = FakeAirQualityDataSource(reading: fakeReading(index: 55));
      final repository = CachedAirQualityRepository(
        source,
        cache: const AirQualityCache(),
      );

      expect((await repository.getCurrent(testLocation)).index, 55);
      expect(source.calls, 1, reason: 'cache com mais de 30 min venceu');

      source.reading = fakeReading(index: 70);
      expect((await repository.getCurrent(_farAway)).index, 70);
      expect(source.calls, 2, reason: 'cache de outra região não serve');
    });

    test('loadFresh respeita o prazo exato da validade', () async {
      final savedAt = DateTime.utc(2026, 12, 1, 12);
      const cache = AirQualityCache();
      await cache.save(
        fakeReading(index: 20),
        location: testLocation,
        savedAt: savedAt,
      );
      Future<HomeAirQuality?> at(Duration age) => cache.loadFresh(
        location: testLocation,
        maxAge: CachedAirQualityRepository.defaultFreshFor,
        now: savedAt.add(age),
      );

      expect(await at(const Duration(minutes: 29)), isNotNull);
      expect(await at(const Duration(minutes: 30)), isNull);
    });
  });

  group('Alertas personalizados de piora', () {
    test(
      'dispara a partir do nível escolhido e nunca com dado desatualizado',
      () {
        final high = fakeReading(index: 90, risk: RespiratoryRisk.high);
        expect(
          shouldTriggerRiskAlert(high, minRisk: RespiratoryRisk.moderate),
          isTrue,
        );
        expect(
          shouldTriggerRiskAlert(high, minRisk: RespiratoryRisk.high),
          isTrue,
        );
        expect(
          shouldTriggerRiskAlert(high, minRisk: RespiratoryRisk.critical),
          isFalse,
        );
        expect(
          shouldTriggerRiskAlert(
            fakeReading(risk: RespiratoryRisk.critical, isStale: true),
            minRisk: RespiratoryRisk.moderate,
          ),
          isFalse,
        );
      },
    );

    test('na janela de espera só avisa de novo se o ar piorar', () {
      final sent = DateTime(2026, 12, 1, 10);
      bool again(RespiratoryRisk current, Duration after) => shouldSendAgain(
        current: current,
        lastRisk: RespiratoryRisk.high,
        lastSentAt: sent,
        now: sent.add(after),
        cooldown: const Duration(hours: 6),
      );

      expect(again(RespiratoryRisk.high, const Duration(hours: 1)), isFalse);
      expect(
        again(RespiratoryRisk.moderate, const Duration(hours: 1)),
        isFalse,
      );
      expect(again(RespiratoryRisk.critical, const Duration(hours: 1)), isTrue);
      expect(again(RespiratoryRisk.high, const Duration(hours: 6)), isTrue);
      expect(
        shouldSendAgain(
          current: RespiratoryRisk.moderate,
          lastRisk: null,
          lastSentAt: null,
          now: sent,
          cooldown: const Duration(hours: 6),
        ),
        isTrue,
      );
    });

    test('nível escolhido é salvo no aparelho e começa em Alto', () async {
      SharedPreferences.setMockInitialValues({});
      const repository = LocalSettingsRepository();
      expect((await repository.load()).alertMinRisk, RespiratoryRisk.high);

      await repository.save(
        const AppSettings(alertMinRisk: RespiratoryRisk.moderate),
      );
      expect((await repository.load()).alertMinRisk, RespiratoryRisk.moderate);
    });

    testWidgets('Perfil escolhe o nível e a Home avisa com risco Moderado', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2280);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      final riskAlerts = FakeRiskAlertService();
      await tester.pumpWidget(
        testApp(
          const ProfileScreen(),
          riskAlerts: riskAlerts,
          dataSource: FakeAirQualityDataSource(
            reading: fakeReading(
              index: 60,
              band: AirQualityBand.moderate,
              risk: RespiratoryRisk.moderate,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ProfileScreen)),
      );
      container.listen(riskAlertMonitorProvider, (_, _) {});
      await tester.pumpAndSettle();

      // Padrão "Alto": risco moderado não avisa.
      expect(find.text('Avisar quando o risco chegar a'), findsOneWidget);
      expect(riskAlerts.alerts, isEmpty);

      await tester.ensureVisible(find.text('Moderado'));
      await tester.tap(find.text('Moderado'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Mais avisos: indicado para asma, bronquite, crianças e idosos.',
        ),
        findsOneWidget,
      );
      expect(riskAlerts.alerts, hasLength(1));
      expect(riskAlerts.alerts.single.risk, RespiratoryRisk.moderate);
    });
  });
}
