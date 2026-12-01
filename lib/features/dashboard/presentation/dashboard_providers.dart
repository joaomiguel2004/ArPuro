import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../report/domain/report_models.dart';
import '../../report/presentation/report_providers.dart';
import '../domain/public_dashboard_stats.dart';

/// Período escolhido no painel. Começa nos últimos 30 dias, a janela em que
/// um foco ainda pode aparecer no mapa.
final dashboardRangeProvider = StateProvider.autoDispose<ReportTimeRange>(
  (ref) => ReportTimeRange.last30Days,
);

/// Estatísticas do painel, recalculadas quando chegam denúncias novas ou o
/// período muda. Usa as mesmas denúncias do mapa (Firestore + cache offline).
final publicDashboardStatsProvider =
    Provider.autoDispose<AsyncValue<PublicDashboardStats>>((ref) {
      final range = ref.watch(dashboardRangeProvider);
      return ref
          .watch(reportsProvider)
          .whenData(
            (reports) => PublicDashboardStats.compute(
              reports: reports,
              now: DateTime.now(),
              range: range,
            ),
          );
    });
