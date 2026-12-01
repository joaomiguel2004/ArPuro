import '../../report/domain/pollution_report.dart';
import '../../report/domain/report_models.dart';

/// Barra do gráfico de evolução: quantos focos foram notificados no intervalo
/// `[start, end)`.
class DashboardBucket {
  final DateTime start;
  final DateTime end;
  final int count;

  const DashboardBucket({
    required this.start,
    required this.end,
    required this.count,
  });
}

/// Granularidade do gráfico de evolução, escolhida pelo período do filtro.
enum DashboardTimelineUnit { hours, days, weeks }

/// Estatísticas consolidadas das notificações para órgãos públicos
/// (Aditivo Unidade II: "painel consolidado para órgãos públicos").
///
/// Calculadas a partir das mesmas denúncias anônimas que alimentam o mapa,
/// sem nenhuma coleção extra no Firestore. Focos ocultos como spam pela
/// comunidade ficam fora dos totais e aparecem só em [hiddenAsSpam].
class PublicDashboardStats {
  /// Focos válidos (não marcados como spam) no período.
  final int total;

  /// Ainda visíveis no mapa: nem resolvidos nem expirados.
  final int active;

  /// Resolvidos por votação da comunidade.
  final int resolved;

  /// Saíram do mapa após [PollutionReport.maxActiveAge] sem resolução.
  final int expired;

  /// Ocultos por sinalização de spam (fora de [total]).
  final int hiddenAsSpam;

  /// Soma de quem relatou cada foco (autor + "Eu também vi isso").
  final int confirmations;

  /// Contagem por categoria, com todas as categorias presentes.
  final Map<ReportCategory, int> byCategory;

  final DashboardTimelineUnit timelineUnit;
  final List<DashboardBucket> timeline;

  const PublicDashboardStats({
    required this.total,
    required this.active,
    required this.resolved,
    required this.expired,
    required this.hiddenAsSpam,
    required this.confirmations,
    required this.byCategory,
    required this.timelineUnit,
    required this.timeline,
  });

  /// Fração dos focos válidos que a comunidade marcou como resolvidos.
  double get resolutionRate => total == 0 ? 0 : resolved / total;

  /// Categoria com mais focos no período, ou `null` se não houver focos.
  ReportCategory? get topCategory {
    ReportCategory? top;
    var topCount = 0;
    for (final entry in byCategory.entries) {
      if (entry.value > topCount) {
        top = entry.key;
        topCount = entry.value;
      }
    }
    return top;
  }

  static PublicDashboardStats compute({
    required List<PollutionReport> reports,
    required DateTime now,
    required ReportTimeRange range,
  }) {
    final maxAge = range.maxAge;
    final inRange = [
      for (final report in reports)
        if (maxAge == null || now.difference(report.createdAt) <= maxAge)
          report,
    ];

    var active = 0;
    var resolved = 0;
    var expired = 0;
    var spam = 0;
    var confirmations = 0;
    final byCategory = {for (final c in ReportCategory.values) c: 0};
    final valid = <PollutionReport>[];

    for (final report in inRange) {
      if (report.isSpamHidden) {
        spam++;
        continue;
      }
      valid.add(report);
      confirmations += report.confirmations;
      byCategory[report.category] = byCategory[report.category]! + 1;
      if (report.isResolved) {
        resolved++;
      } else if (report.isExpiredAt(now)) {
        expired++;
      } else {
        active++;
      }
    }

    final (unit, bucketSize, bucketCount) = switch (range) {
      ReportTimeRange.last24h => (
        DashboardTimelineUnit.hours,
        const Duration(hours: 4),
        6,
      ),
      ReportTimeRange.last7Days => (
        DashboardTimelineUnit.days,
        const Duration(days: 1),
        7,
      ),
      ReportTimeRange.last30Days => (
        DashboardTimelineUnit.days,
        const Duration(days: 5),
        6,
      ),
      ReportTimeRange.all => (
        DashboardTimelineUnit.weeks,
        const Duration(days: 7),
        8,
      ),
    };

    final timeline = <DashboardBucket>[];
    for (var i = bucketCount; i > 0; i--) {
      final start = now.subtract(bucketSize * i);
      final end = now.subtract(bucketSize * (i - 1));
      var count = 0;
      for (final report in valid) {
        final at = report.createdAt;
        final isLast = i == 1;
        if (!at.isBefore(start) &&
            (at.isBefore(end) || (isLast && !at.isAfter(end)))) {
          count++;
        }
      }
      timeline.add(DashboardBucket(start: start, end: end, count: count));
    }

    return PublicDashboardStats(
      total: valid.length,
      active: active,
      resolved: resolved,
      expired: expired,
      hiddenAsSpam: spam,
      confirmations: confirmations,
      byCategory: byCategory,
      timelineUnit: unit,
      timeline: timeline,
    );
  }
}
