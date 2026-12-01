import 'package:arpuro/features/home/presentation/home_screen.dart';
import 'package:arpuro/features/map/widgets/map_filter_chips.dart';
import 'package:arpuro/features/report/domain/pollution_report.dart';
import 'package:arpuro/features/report/domain/report_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_app.dart';

void _phoneScreen(WidgetTester tester) {
  // Pixel 2 / Android 8 de entrada: 360 x 640 dp.
  tester.view.physicalSize = const Size(1080, 1920);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Filtros do mapa cabem em 360 dp e mostram o resumo ativo', (
    WidgetTester tester,
  ) async {
    _phoneScreen(tester);
    await tester.pumpWidget(testApp(const HomeScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mapa'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Filtrar focos'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(MapFilterSheet), findsOneWidget);
    // Todas as opções visíveis, sem rolar para o lado.
    for (final text in [
      '⚠️ Outros',
      '🏭 Indústria',
      'Últimos 30 dias',
      'Todos os períodos',
    ]) {
      final rect = tester.getRect(find.text(text));
      expect(rect.right, lessThanOrEqualTo(360), reason: text);
    }

    await tester.tap(find.text('🔥 Queimadas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Últimos 30 dias'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pronto'));
    await tester.pumpAndSettle();

    expect(find.text('🔥 Queimadas · Últimos 30 dias'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Foco a milhares de km não vira "Atenção na Região"', (
    WidgetTester tester,
  ) async {
    final farFire = PollutionReport(
      id: 'far-fire',
      category: ReportCategory.queimada,
      createdAt: DateTime.now().subtract(const Duration(hours: 1)),
      latitude: 37.42, // Califórnia, longe do testLocation (Aracaju)
      longitude: -122.08,
      geohash: '',
    );
    await tester.pumpWidget(
      testApp(const HomeScreen(), reports: FakeReportRepository([farFire])),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mapa'));
    await tester.pumpAndSettle();

    expect(find.text('Atenção na Região'), findsNothing);
    expect(find.text('Sem focos por perto'), findsOneWidget);
    expect(
      find.text('Nenhuma ocorrência a até 10 km de você.'),
      findsOneWidget,
    );
  });
}
