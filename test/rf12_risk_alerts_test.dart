import 'package:arpuro/features/home/domain/air_quality.dart';
import 'package:arpuro/features/home/domain/risk_alert_service.dart';
import 'package:arpuro/features/home/presentation/home_screen.dart';
import 'package:arpuro/features/profile/presentation/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_app.dart';

void main() {
  test('shouldTriggerCriticalAlert exige risco crítico e leitura atual', () {
    expect(
      shouldTriggerCriticalAlert(
        fakeReading(
          index: 90,
          band: AirQualityBand.severe,
          risk: RespiratoryRisk.critical,
        ),
      ),
      isTrue,
    );
    expect(
      shouldTriggerCriticalAlert(
        fakeReading(
          index: 90,
          band: AirQualityBand.severe,
          risk: RespiratoryRisk.critical,
          isStale: true,
        ),
      ),
      isFalse,
    );
    expect(
      shouldTriggerCriticalAlert(
        fakeReading(
          index: 65,
          band: AirQualityBand.poor,
          risk: RespiratoryRisk.high,
        ),
      ),
      isFalse,
    );
  });

  testWidgets(
    'RF12: dispara alerta local e banner quando o ar fica crítico e respeita opt-out',
    (WidgetTester tester) async {
      final riskAlerts = FakeRiskAlertService();
      final dataSource = FakeAirQualityDataSource()
        ..reading = fakeReading(
          index: 92,
          band: AirQualityBand.severe,
          risk: RespiratoryRisk.critical,
          riskGuidance: 'Evite sair de casa sem necessidade.',
        );

      await tester.pumpWidget(
        testApp(
          const HomeScreen(),
          dataSource: dataSource,
          riskAlerts: riskAlerts,
        ),
      );
      await tester.pumpAndSettle();

      // Notificação local disparada e banner visível na Home.
      expect(riskAlerts.alerts, hasLength(1));
      expect(find.text('Alerta Crítico de Qualidade do Ar'), findsOneWidget);

      // Toque em "Ver orientações" leva direto para o Guia de Saúde (aba 3).
      await tester.tap(find.text('Ver orientações'));
      await tester.pumpAndSettle();
      expect(find.text('Guia de Saúde'), findsOneWidget);

      // Volta ao Início e desativa "Notificações de Risco" no Perfil.
      await tester.tap(find.text('Início'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('U'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);

      final switches = find.byType(Switch);
      await tester.ensureVisible(switches.first);
      await tester.tap(switches.first); // Desliga Notificações de Risco
      await tester.pumpAndSettle();

      // Reativar solicita permissão explícita ao serviço.
      await tester.tap(switches.first);
      await tester.pumpAndSettle();
      expect(riskAlerts.permissionRequests, 1);

      // Desliga de novo e volta à Home: banner crítico não aparece mais.
      await tester.tap(switches.first);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      expect(find.text('Alerta Crítico de Qualidade do Ar'), findsNothing);
    },
  );
}
