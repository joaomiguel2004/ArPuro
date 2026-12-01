import 'package:arpuro/features/dashboard/domain/public_dashboard_stats.dart';
import 'package:arpuro/features/dashboard/presentation/public_dashboard_screen.dart';
import 'package:arpuro/features/profile/presentation/profile_screen.dart';
import 'package:arpuro/features/report/domain/pollution_report.dart';
import 'package:arpuro/features/report/domain/report_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_app.dart';

final _now = DateTime(2026, 12, 1, 12);

PollutionReport _report(
  String id,
  ReportCategory category,
  Duration age, {
  int confirmations = 1,
  int resolutionVotes = 0,
  int spamFlags = 0,
}) => PollutionReport(
  id: id,
  category: category,
  createdAt: _now.subtract(age),
  latitude: -10.9,
  longitude: -37.0,
  geohash: '',
  confirmations: confirmations,
  resolutionVotes: resolutionVotes,
  spamFlags: spamFlags,
);

final _reports = [
  _report(
    'a',
    ReportCategory.queimada,
    const Duration(hours: 2),
    confirmations: 4,
  ),
  _report('b', ReportCategory.queimada, const Duration(days: 2)),
  _report(
    'c',
    ReportCategory.aguaEsgoto,
    const Duration(days: 3),
    resolutionVotes: 3,
  ),
  _report('d', ReportCategory.lixoEntulho, const Duration(days: 40)),
  _report('e', ReportCategory.industria, const Duration(days: 1), spamFlags: 3),
];

void main() {
  group('PublicDashboardStats', () {
    test(
      'separa ativos, resolvidos, expirados e spam em todos os períodos',
      () {
        final stats = PublicDashboardStats.compute(
          reports: _reports,
          now: _now,
          range: ReportTimeRange.all,
        );

        expect(stats.total, 4); // spam fica fora do total
        expect(stats.active, 2);
        expect(stats.resolved, 1);
        expect(stats.expired, 1);
        expect(stats.hiddenAsSpam, 1);
        expect(stats.confirmations, 7);
        expect(stats.resolutionRate, 0.25);
        expect(stats.topCategory, ReportCategory.queimada);
        expect(stats.byCategory[ReportCategory.industria], 0);
        expect(stats.byCategory.keys, containsAll(ReportCategory.values));
      },
    );

    test('filtro de período limita os focos e o gráfico soma o total', () {
      final week = PublicDashboardStats.compute(
        reports: _reports,
        now: _now,
        range: ReportTimeRange.last7Days,
      );
      expect(week.total, 3);
      expect(week.expired, 0);
      expect(week.timelineUnit, DashboardTimelineUnit.days);
      expect(week.timeline, hasLength(7));
      expect(week.timeline.fold<int>(0, (s, b) => s + b.count), week.total);
      // O foco de 2 horas atrás cai no último dia.
      expect(week.timeline.last.count, 1);

      final day = PublicDashboardStats.compute(
        reports: _reports,
        now: _now,
        range: ReportTimeRange.last24h,
      );
      expect(day.total, 1);
      expect(day.timeline, hasLength(6));
      expect(day.timelineUnit, DashboardTimelineUnit.hours);
    });

    test('sem denúncias o painel fica zerado sem dividir por zero', () {
      final stats = PublicDashboardStats.compute(
        reports: const [],
        now: _now,
        range: ReportTimeRange.last30Days,
      );
      expect(stats.total, 0);
      expect(stats.resolutionRate, 0);
      expect(stats.topCategory, isNull);
      expect(stats.timeline.every((b) => b.count == 0), isTrue);
    });
  });

  testWidgets(
    'Perfil abre o Painel para gestores com estatísticas e exportação',
    (WidgetTester tester) async {
      // Tela de um Android de entrada (360 x 760 dp), sem estouro de layout.
      tester.view.physicalSize = const Size(1080, 2280);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(testApp(const ProfileScreen()));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Painel para gestores'));
      await tester.tap(find.text('Painel para gestores'));
      await tester.pumpAndSettle();

      expect(find.byType(PublicDashboardScreen), findsOneWidget);
      expect(find.text('Focos notificados'), findsOneWidget);
      expect(find.text('Focos por categoria'), findsOneWidget);
      // sampleReports: 1 queimada + 1 água/esgoto, ambos ativos.
      expect(find.text('2'), findsWidgets);
      expect(find.text('0%'), findsOneWidget);

      await tester.tap(find.text('Últimas 24h'));
      await tester.pumpAndSettle();
      expect(find.text('Focos notificados a cada 4 horas'), findsOneWidget);

      await tester.ensureVisible(
        find.text('Exportar Dados Regionais (.PDF / .CSV)'),
      );
      expect(
        find.text('Exportar Dados Regionais (.PDF / .CSV)'),
        findsOneWidget,
      );
    },
  );
}
