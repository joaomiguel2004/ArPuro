import 'package:arpuro/features/health/domain/seasonal_forecast.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:arpuro/features/home/presentation/home_screen.dart';

import 'helpers/test_app.dart';

void main() {
  testWidgets(
    'Navigates to Saúde tab, interacts with check-in and Tendência modal, and returns to Início',
    (WidgetTester tester) async {
      await tester.pumpWidget(testApp(const HomeScreen()));
      await tester.pumpAndSettle();

      // Starts on Início
      expect(find.text('Qualidade Boa'), findsOneWidget);

      // Tap Saúde in bottom navigation bar
      await tester.tap(find.text('Saúde'));
      await tester.pumpAndSettle();

      // Saúde screen content is visible
      expect(find.text('Guia de Saúde'), findsOneWidget);
      expect(find.text('Ar Limpo & Seguro'), findsOneWidget);
      expect(
        find.text(
          'Nenhuma restrição para asmáticos e idosos nas próximas 6 horas.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('subíndice'), findsNothing);
      expect(find.text('Como você está respirando hoje?'), findsOneWidget);
      expect(find.text('Recomendações do Dia'), findsOneWidget);
      expect(find.text('Atividades Externas'), findsOneWidget);
      expect(find.text('Atenção à Hidratação'), findsOneWidget);

      // Tap Fadiga and Tosse options
      await tester.tap(find.text('Fadiga'));
      await tester.pump();
      await tester.tap(find.text('Tosse'));
      await tester.pump();

      // Tap Tendência to open Previsão Sazonal sheet com dados dinâmicos
      await tester.ensureVisible(find.text('Tendência'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tendência'));
      await tester.pumpAndSettle();

      final currentMonth = DateTime.now().month;
      expect(find.text('Previsão Sazonal'), findsOneWidget);
      expect(find.text('Localização atual • Próximos 4 meses'), findsOneWidget);
      for (var offset = 0; offset < 4; offset++) {
        final month = ((currentMonth - 1 + offset) % 12) + 1;
        expect(find.text(seasonalShortMonth(month)), findsOneWidget);
      }
      expect(find.text('ALERTA CRÍTICO SAZONAL'), findsOneWidget);

      // Dismiss sheet using action button
      await tester.tap(find.text('Entendi, preparar inalador'));
      await tester.pumpAndSettle();
      expect(find.text('Previsão Sazonal'), findsNothing);

      // Navigate back to Início
      await tester.tap(find.text('Início'));
      await tester.pumpAndSettle();
      expect(find.text('Qualidade Boa'), findsOneWidget);
    },
  );
}
