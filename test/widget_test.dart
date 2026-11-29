import 'package:arpuro/features/health/presentation/health_screen.dart';
import 'package:arpuro/features/home/presentation/home_screen.dart';
import 'package:arpuro/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_app.dart';

void main() {
  testWidgets('Splash faz login anônimo e abre a Home', (tester) async {
    final auth = FakeAuthService();
    await tester.pumpWidget(
      testApp(const ArPuroApp(), auth: auth, wrapInMaterialApp: false),
    );

    expect(find.text('ArPuro'), findsOneWidget);
    expect(auth.calls, 1);

    // Animação da splash (2,5 s) + transição para a Home.
    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pumpAndSettle();

    expect(find.text('Qualidade Boa'), findsOneWidget);
    expect(find.text('A qualidade do ar está satisfatória.'), findsOneWidget);
    expect(find.textContaining('Poluente de maior índice'), findsNothing);
    expect(find.textContaining('Dados horários até'), findsNothing);
  });

  testWidgets('Home e Saúde exibem mensagens de erro sem resquícios de backend', (
    tester,
  ) async {
    await tester.pumpWidget(
      testApp(
        const HomeScreen(),
        dataSource: FakeAirQualityDataSource(error: Exception('sem rede')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Qualidade do ar indisponível'), findsOneWidget);
    expect(
      find.text('O serviço de qualidade do ar ainda não foi configurado.'),
      findsNothing,
    );

    await tester.pumpWidget(
      testApp(
        const Scaffold(body: HealthScreen()),
        dataSource: FakeAirQualityDataSource(error: Exception('sem rede')),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Elas serão exibidas quando o índice de qualidade do ar for carregado.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Cabeçalho da Home exibe o horário da atualização real', (
    tester,
  ) async {
    final now = DateTime.now();
    await tester.pumpWidget(
      testApp(
        const HomeScreen(),
        dataSource: FakeAirQualityDataSource(
          reading: fakeReading(
            observedAt: DateTime(now.year, now.month, now.day, 22, 0),
            updatedAt: DateTime(now.year, now.month, now.day, 22, 18),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Localização atual · Hoje, 22:18'), findsOneWidget);
  });
}
