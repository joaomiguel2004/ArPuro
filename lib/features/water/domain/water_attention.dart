import '../../../core/utils/geo_distance.dart';
import '../../report/domain/pollution_report.dart';
import '../../report/domain/report_models.dart';

/// Nível do indicador de atenção com a água, no mesmo semáforo do app.
///
/// Não é uma medição da água da torneira: não existe dado público em tempo
/// real por bairro. O indicador cruza as denúncias da comunidade com o
/// clima para avisar quando vale ter mais cuidado.
enum WaterAttentionLevel {
  normal,
  attention,
  high;

  String get label => switch (this) {
    WaterAttentionLevel.normal => 'Sem alertas',
    WaterAttentionLevel.attention => 'Atenção',
    WaterAttentionLevel.high => 'Cuidado redobrado',
  };

  int get colorValue => switch (this) {
    WaterAttentionLevel.normal => 0xFF059669,
    WaterAttentionLevel.attention => 0xFFD97706,
    WaterAttentionLevel.high => 0xFFDC2626,
  };

  int get backgroundColorValue => switch (this) {
    WaterAttentionLevel.normal => 0xFFECFDF5,
    WaterAttentionLevel.attention => 0xFFFFFBEB,
    WaterAttentionLevel.high => 0xFFFEF2F2,
  };
}

/// Clima recente que influencia a água: chuva arrasta esgoto para córregos
/// e reservatórios; calor de vários dias favorece cianobactérias.
class WaterWeather {
  /// Chuva acumulada nas últimas 24 horas, em milímetros.
  final double rainLast24hMm;

  /// Dias seguidos (até hoje) com máxima de pelo menos [hotDayCelsius].
  final int hotDaysInRow;

  static const hotDayCelsius = 30.0;

  const WaterWeather({required this.rainLast24hMm, required this.hotDaysInRow});
}

/// Resultado do indicador, com os motivos em linguagem simples.
class WaterAttention {
  static const nearbyRadiusMeters = 2000.0;
  static const moderateRainMm = 20.0;
  static const heavyRainMm = 50.0;
  static const hotStreakDays = 3;

  final WaterAttentionLevel level;
  final List<String> reasons;
  final int nearbySewageReports;

  /// `null` quando o clima não pôde ser consultado (ex.: sem internet).
  final WaterWeather? weather;

  const WaterAttention({
    required this.level,
    required this.reasons,
    required this.nearbySewageReports,
    required this.weather,
  });

  String get headline => switch (level) {
    WaterAttentionLevel.normal => 'Nenhum sinal de risco perto de você',
    WaterAttentionLevel.attention => 'Tenha cuidado com a água hoje',
    WaterAttentionLevel.high => 'Evite beber água sem tratar',
  };

  static WaterAttention evaluate({
    required List<PollutionReport> reports,
    required double latitude,
    required double longitude,
    required DateTime now,
    WaterWeather? weather,
  }) {
    var score = 0;
    final reasons = <String>[];

    final nearby = reports.where(
      (report) =>
          report.category == ReportCategory.aguaEsgoto &&
          report.isVisibleOnMap(now) &&
          distanceBetweenMeters(
                latitude,
                longitude,
                report.latitude,
                report.longitude,
              ) <=
              nearbyRadiusMeters,
    );
    final sewage = nearby.length;
    if (sewage > 0) {
      score += sewage >= 3 ? 2 : 1;
      reasons.add(
        sewage == 1
            ? '1 foco de água/esgoto notificado a até 2 km.'
            : '$sewage focos de água/esgoto notificados a até 2 km.',
      );
    }

    if (weather != null) {
      final rain = weather.rainLast24hMm;
      if (rain >= heavyRainMm) {
        score += 2;
        reasons.add(
          'Chuva forte nas últimas 24 h (${rain.round()} mm): a enxurrada '
          'pode levar esgoto para córregos e reservatórios.',
        );
      } else if (rain >= moderateRainMm) {
        score += 1;
        reasons.add('Chuva nas últimas 24 h (${rain.round()} mm).');
      }
      if (weather.hotDaysInRow >= hotStreakDays) {
        score += 1;
        reasons.add(
          'Calor acima de 30 °C há ${weather.hotDaysInRow} dias, o que '
          'favorece cianobactérias em rios e represas.',
        );
      }
    }

    final level = score == 0
        ? WaterAttentionLevel.normal
        : score <= 2
        ? WaterAttentionLevel.attention
        : WaterAttentionLevel.high;

    return WaterAttention(
      level: level,
      reasons: reasons,
      nearbySewageReports: sewage,
      weather: weather,
    );
  }
}

/// Fonte do clima recente usado pelo indicador.
abstract interface class WaterWeatherDataSource {
  Future<WaterWeather> fetch({
    required double latitude,
    required double longitude,
    required DateTime now,
  });
}
