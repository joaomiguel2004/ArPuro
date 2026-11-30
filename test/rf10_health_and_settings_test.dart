import 'package:arpuro/features/health/domain/breathing_status.dart';
import 'package:arpuro/features/health/domain/health_guidance.dart';
import 'package:arpuro/features/health/presentation/health_screen.dart';
import 'package:arpuro/features/home/domain/air_quality.dart';
import 'package:arpuro/features/home/presentation/home_screen.dart';
import 'package:arpuro/features/profile/data/settings_repository.dart';
import 'package:arpuro/features/profile/domain/app_settings.dart';
import 'package:arpuro/features/profile/presentation/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_app.dart';

void main() {
  test('RF10: LocalSettingsRepository persiste grupos, chaves e check-in no mesmo dia', () async {
    SharedPreferences.setMockInitialValues({});
    var currentTime = DateTime(2026, 11, 30, 14, 0);
    final repo = LocalSettingsRepository(now: () => currentTime);

    await repo.save(
      AppSettings(
        healthGroups: const {HealthGroup.asthmatic, HealthGroup.children},
        notificationsEnabled: false,
        anonymousByDefault: false,
        breathingStatus: BreathingStatus.cough,
        breathingUpdatedAt: currentTime,
      ),
    );

    final sameDay = await repo.load();
    expect(sameDay.healthGroups, {HealthGroup.asthmatic, HealthGroup.children});
    expect(sameDay.notificationsEnabled, isFalse);
    expect(sameDay.anonymousByDefault, isFalse);
    expect(sameDay.breathingStatus, BreathingStatus.cough);

    // No dia seguinte, o check-in diário volta para ótimo, mantendo perfil e chaves.
    currentTime = DateTime(2026, 12, 1, 8, 30);
    final nextDay = await repo.load();
    expect(nextDay.healthGroups, {HealthGroup.asthmatic, HealthGroup.children});
    expect(nextDay.notificationsEnabled, isFalse);
    expect(nextDay.breathingStatus, BreathingStatus.optimal);
  });

  test('RF10: recomendações combinam faixa do IQAr, grupos sensíveis e sintomas', () {
    final reading = fakeReading(
      index: 62,
      band: AirQualityBand.poor,
      risk: RespiratoryRisk.high,
    );
    const settings = AppSettings(
      healthGroups: {HealthGroup.children, HealthGroup.elderly},
      breathingStatus: BreathingStatus.cough,
    );

    final items = buildPersonalizedRecommendations(
      reading: reading,
      settings: settings,
    );
    final titles = items.map((e) => e.title).toList();

    expect(titles, contains('Atividades Externas'));
    expect(titles, contains('Atenção à Tosse Hoje'));
    expect(titles, contains('Proteção para Crianças'));
    expect(titles, contains('Cuidados com Idosos'));
    expect(titles, isNot(contains('Cuidados para Asma')));
  });

  test('RF10: banner amigável da aba Saúde evita termos técnicos em todas as faixas', () {
    for (final band in AirQualityBand.values) {
      final banner = buildFriendlyHealthBanner(
        fakeReading(index: 25, band: band, isStale: band == AirQualityBand.good),
      );
      expect(banner.title, isNotEmpty);
      expect(banner.description, isNot(contains('IQAr')));
      expect(banner.description, isNot(contains('subíndice')));
      expect(banner.description, isNot(contains('MP2,5')));
    }
  });

  testWidgets(
    'RF10: chips de saúde no Perfil atualizam recomendações personalizadas na aba Saúde',
    (WidgetTester tester) async {
      await tester.pumpWidget(testApp(const HomeScreen()));
      await tester.pumpAndSettle();

      // Abre o Perfil pelo avatar no cabeçalho da Home.
      await tester.tap(find.text('U'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);

      // Ativa grupo "Crianças" no perfil de saúde.
      await tester.tap(find.text('Crianças'));
      await tester.pumpAndSettle();

      // Volta para a Home e navega até Saúde.
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saúde'));
      await tester.pumpAndSettle();
      expect(find.byType(HealthScreen), findsOneWidget);

      expect(find.text('Cuidados para Asma'), findsOneWidget);
      expect(find.text('Proteção para Crianças'), findsOneWidget);

      // Marca sintoma "Tosse" no check-in diário e confere recomendação dedicada.
      await tester.tap(find.text('Tosse'));
      await tester.pumpAndSettle();
      expect(find.text('Atenção à Tosse Hoje'), findsOneWidget);
    },
  );
}
