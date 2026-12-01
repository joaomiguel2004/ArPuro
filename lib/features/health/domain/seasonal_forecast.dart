import '../../../core/utils/geo_distance.dart';
import '../../home/domain/air_quality.dart';
import '../../report/domain/pollution_report.dart';
import '../../report/domain/report_models.dart';
import 'health_guidance.dart';

const _shortMonthNames = [
  'JAN',
  'FEV',
  'MAR',
  'ABR',
  'MAI',
  'JUN',
  'JUL',
  'AGO',
  'SET',
  'OUT',
  'NOV',
  'DEZ',
];

const _fullMonthNames = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];

String seasonalShortMonth(int month) => _shortMonthNames[(month - 1) % 12];
String seasonalFullMonth(int month) => _fullMonthNames[(month - 1) % 12];

/// Dados mensais reais de tendência sazonal (histórico Open-Meteo CAMS +
/// ocorrências da comunidade no Firestore).
class SeasonalMonthPoint {
  final int month;
  final int referenceYear;
  final int averageIqar;
  final int peakIqar;
  final AirQualityBand band;
  final String dominantPollutant;
  final int communityFireReports;
  final int communityTotalReports;
  final double relativeFill;

  const SeasonalMonthPoint({
    required this.month,
    required this.referenceYear,
    required this.averageIqar,
    required this.peakIqar,
    required this.band,
    required this.dominantPollutant,
    this.communityFireReports = 0,
    this.communityTotalReports = 0,
    required this.relativeFill,
  });

  String get shortLabel => seasonalShortMonth(month);
  String get fullName => seasonalFullMonth(month);

  SeasonalMonthPoint copyWith({
    int? communityFireReports,
    int? communityTotalReports,
  }) {
    return SeasonalMonthPoint(
      month: month,
      referenceYear: referenceYear,
      averageIqar: averageIqar,
      peakIqar: peakIqar,
      band: band,
      dominantPollutant: dominantPollutant,
      communityFireReports: communityFireReports ?? this.communityFireReports,
      communityTotalReports:
          communityTotalReports ?? this.communityTotalReports,
      relativeFill: relativeFill,
    );
  }
}

/// Série sazonal dos próximos 4 meses para a localização atual do usuário.
class SeasonalForecast {
  static const double _regionalRadiusMeters = 50000;

  final String locationLabel;
  final List<SeasonalMonthPoint> months;
  final int totalCommunityReports;
  final int totalFireReports;
  final DateTime updatedAt;
  final bool isStale;
  final String sourceLabel;

  const SeasonalForecast({
    required this.locationLabel,
    required this.months,
    this.totalCommunityReports = 0,
    this.totalFireReports = 0,
    required this.updatedAt,
    this.isStale = false,
    required this.sourceLabel,
  });

  SeasonalMonthPoint get peakMonth {
    var best = months.first;
    for (final point in months.skip(1)) {
      if (point.peakIqar > best.peakIqar ||
          (point.peakIqar == best.peakIqar &&
              point.averageIqar > best.averageIqar)) {
        best = point;
      }
    }
    return best;
  }

  SeasonalMonthPoint? get firePeakMonth {
    if (totalFireReports == 0) return null;
    var best = months.first;
    for (final point in months.skip(1)) {
      if (point.communityFireReports > best.communityFireReports) {
        best = point;
      }
    }
    return best.communityFireReports > 0 ? best : null;
  }

  bool get isCriticalPeak => peakMonth.band.index >= AirQualityBand.poor.index;
  bool get isModeratePeak => peakMonth.band == AirQualityBand.moderate;

  String get alertTitle {
    if (isCriticalPeak) return 'ALERTA CRÍTICO SAZONAL';
    if (isModeratePeak) return 'ATENÇÃO SAZONAL NA REGIÃO';
    return 'TENDÊNCIA FAVORÁVEL NA REGIÃO';
  }

  String get alertDescription {
    final peak = peakMonth;
    final base =
        'No histórico do mesmo período do ano anterior (${peak.referenceYear}) para esta região, '
        '${peak.fullName} concentrou o maior pico (IQAr ${peak.peakIqar}, média ${peak.averageIqar}, poluente ${peak.dominantPollutant}).';

    final firePeak = firePeakMonth;
    if (totalFireReports > 0 && firePeak != null) {
      final share = ((firePeak.communityFireReports / totalFireReports) * 100)
          .round();
      return '$base Na comunidade, $share% das queimadas registradas '
          '(${firePeak.communityFireReports} de $totalFireReports) ocorreram em ${firePeak.fullName}.';
    }
    if (totalCommunityReports > 0) {
      return '$base Há $totalCommunityReports denúncia(s) regional(is) registrada(s) nesse recorte mensal.';
    }
    return base;
  }

  SeasonalAlertSummary toCardSummary() {
    final current = months.first;
    final peak = peakMonth;
    final seasonHeadline = switch (peak.band) {
      AirQualityBand.good => '${current.fullName}:\nAr Favorável',
      AirQualityBand.moderate => '${current.fullName}:\nAtenção Moderada',
      _ => '${current.fullName}:\nRisco Elevado',
    };
    final subtitle = totalFireReports > 0
        ? 'Pico histórico em ${peak.shortLabel} (IQAr ${peak.peakIqar}) · $totalFireReports queimadas na rede'
        : 'Pico histórico em ${peak.shortLabel}: IQAr ${peak.peakIqar} (${peak.dominantPollutant})';

    return SeasonalAlertSummary(headline: seasonHeadline, subtitle: subtitle);
  }

  SeasonalForecast copyWith({
    String? locationLabel,
    List<SeasonalMonthPoint>? months,
    int? totalCommunityReports,
    int? totalFireReports,
    bool? isStale,
  }) {
    return SeasonalForecast(
      locationLabel: locationLabel ?? this.locationLabel,
      months: months ?? this.months,
      totalCommunityReports:
          totalCommunityReports ?? this.totalCommunityReports,
      totalFireReports: totalFireReports ?? this.totalFireReports,
      updatedAt: updatedAt,
      isStale: isStale ?? this.isStale,
      sourceLabel: sourceLabel,
    );
  }

  /// Enriquece a série histórica com as denúncias reais da região no Firestore.
  SeasonalForecast withCommunityReports(
    List<PollutionReport> reports, {
    required double centerLatitude,
    required double centerLongitude,
    DateTime? now,
  }) {
    final activeMonths = {for (final item in months) item.month};
    final totalByMonth = <int, int>{};
    final firesByMonth = <int, int>{};
    var totalReports = 0;
    var totalFires = 0;
    final cutoff = (now ?? DateTime.now()).subtract(const Duration(days: 366));

    for (final report in reports) {
      if (report.createdAt.isBefore(cutoff)) continue;
      final month = report.createdAt.toLocal().month;
      if (!activeMonths.contains(month)) continue;
      final distance = distanceBetweenMeters(
        centerLatitude,
        centerLongitude,
        report.latitude,
        report.longitude,
      );
      if (distance > _regionalRadiusMeters) continue;

      totalReports++;
      totalByMonth[month] = (totalByMonth[month] ?? 0) + 1;
      if (report.category == ReportCategory.queimada) {
        totalFires++;
        firesByMonth[month] = (firesByMonth[month] ?? 0) + 1;
      }
    }

    return copyWith(
      months: [
        for (final item in months)
          item.copyWith(
            communityTotalReports: totalByMonth[item.month] ?? 0,
            communityFireReports: firesByMonth[item.month] ?? 0,
          ),
      ],
      totalCommunityReports: totalReports,
      totalFireReports: totalFires,
    );
  }
}
