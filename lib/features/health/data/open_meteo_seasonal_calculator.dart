import 'dart:math' as math;

import '../../../core/utils/conama_iqar.dart';
import '../../home/domain/home_location.dart';
import '../domain/seasonal_forecast.dart';

/// Janela histórica de 4 meses correspondente aos próximos 4 meses do ciclo
/// sazonal no ano anterior (ex.: nov/2026 -> nov/2025 a fev/2026).
({DateTime start, DateTime end, List<({int year, int month})> months})
seasonalHistoryWindow(DateTime now) {
  final start = DateTime(now.year - 1, now.month, 1);
  final months = <({int year, int month})>[
    for (var offset = 0; offset < 4; offset++)
      (
        year: DateTime(start.year, start.month + offset, 1).year,
        month: DateTime(start.year, start.month + offset, 1).month,
      ),
  ];
  final last = months.last;
  final end = DateTime(last.year, last.month + 1, 0);
  return (start: start, end: end, months: months);
}

String formatOpenMeteoDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Agrega a série horária histórica do Open-Meteo CAMS em 4 barras mensais
/// seguindo a escala brasileira de IQAr (CONAMA 491/2018).
SeasonalForecast buildSeasonalForecastFromOpenMeteo(
  Map<String, dynamic> payload, {
  required HomeLocation location,
  required DateTime now,
}) {
  final hourly = payload['hourly'];
  if (hourly is! Map<String, dynamic>) {
    throw const FormatException('O Open-Meteo não retornou dados horários.');
  }

  final times = _asList(hourly['time']);
  final pm10List = _asList(hourly['pm10']);
  final pm25List = _asList(hourly['pm2_5']);
  final ozoneList = _asList(hourly['ozone']);
  final offsetValue = payload['utc_offset_seconds'];
  final offsetSeconds = offsetValue is num ? offsetValue.round() : 0;

  final dailyBuckets = <(int, int, int), _DailyAccumulator>{};
  for (var i = 0; i < times.length; i++) {
    final utcTime = parseOpenMeteoTime(times[i], offsetSeconds);
    if (utcTime == null) continue;
    final localTime = utcTime.add(Duration(seconds: offsetSeconds));
    final key = (localTime.year, localTime.month, localTime.day);
    final acc = dailyBuckets.putIfAbsent(key, _DailyAccumulator.new);

    final pm10 = openMeteoNumberAt(pm10List, i);
    if (pm10 != null) acc.addPm10(pm10);

    final pm25 = openMeteoNumberAt(pm25List, i);
    if (pm25 != null) acc.addPm25(pm25);

    final ozone = openMeteoNumberAt(ozoneList, i);
    if (ozone != null) acc.ozoneSamples.add(ozone);
  }

  final dailyByMonth = <(int, int), List<({int index, IqarPollutant pollutant})>>{};
  dailyBuckets.forEach((dayKey, acc) {
    final daily = acc.computeDailyIqar();
    if (daily == null) return;
    final monthKey = (dayKey.$1, dayKey.$2);
    dailyByMonth.putIfAbsent(monthKey, () => []).add(daily);
  });

  if (dailyByMonth.isEmpty) {
    throw const FormatException(
      'O Open-Meteo não retornou dados sazonais válidos.',
    );
  }

  final window = seasonalHistoryWindow(now);
  final rawStats = <({
    int year,
    int month,
    int averageIqar,
    int peakIqar,
    IqarPollutant pollutant,
  })>[];

  for (final target in window.months) {
    final list = dailyByMonth[(target.year, target.month)] ?? const [];
    if (list.isEmpty) {
      rawStats.add((
        year: target.year,
        month: target.month,
        averageIqar: 0,
        peakIqar: 0,
        pollutant: IqarPollutant.pm25,
      ));
      continue;
    }

    final sorted = List.of(list)..sort((a, b) => a.index.compareTo(b.index));
    final sum = sorted.fold<int>(0, (acc, item) => acc + item.index);
    final avg = (sum / sorted.length).round();
    final p95Pos = ((sorted.length - 1) * 0.95).floor();
    final peakEntry = sorted[p95Pos];

    rawStats.add((
      year: target.year,
      month: target.month,
      averageIqar: avg,
      peakIqar: peakEntry.index,
      pollutant: peakEntry.pollutant,
    ));
  }

  final maxPeak = rawStats.map((item) => item.peakIqar).fold(0, math.max);
  final scaleTop = math.max(maxPeak, 60).toDouble();

  final monthPoints = [
    for (final stat in rawStats)
      SeasonalMonthPoint(
        month: stat.month,
        referenceYear: stat.year,
        averageIqar: stat.averageIqar,
        peakIqar: stat.peakIqar,
        band: iqarBandForIndex(stat.peakIqar),
        dominantPollutant: stat.pollutant.label,
        relativeFill: (stat.peakIqar / scaleTop).clamp(0.22, 1.0),
      ),
  ];

  return SeasonalForecast(
    locationLabel: location.label,
    months: monthPoints,
    updatedAt: now.toUtc(),
    isStale: false,
    sourceLabel: 'Open-Meteo CAMS (histórico) + Firestore',
  );
}

List<dynamic> _asList(Object? value) => value is List ? value : const [];

class _DailyAccumulator {
  double _pm10Sum = 0;
  int _pm10Count = 0;
  double _pm25Sum = 0;
  int _pm25Count = 0;
  final List<double> ozoneSamples = [];

  void addPm10(double value) {
    _pm10Sum += value;
    _pm10Count++;
  }

  void addPm25(double value) {
    _pm25Sum += value;
    _pm25Count++;
  }

  ({int index, IqarPollutant pollutant})? computeDailyIqar() {
    final candidates = <({int index, IqarPollutant pollutant})>[];

    if (_pm10Count > 0) {
      final idx = computeConamaSubindex(
        IqarPollutant.pm10,
        _pm10Sum / _pm10Count,
      );
      if (idx != null) candidates.add((index: idx, pollutant: IqarPollutant.pm10));
    }
    if (_pm25Count > 0) {
      final idx = computeConamaSubindex(
        IqarPollutant.pm25,
        _pm25Sum / _pm25Count,
      );
      if (idx != null) candidates.add((index: idx, pollutant: IqarPollutant.pm25));
    }
    final o3Conc = _max8hOrPeak(ozoneSamples);
    if (o3Conc != null) {
      final idx = computeConamaSubindex(IqarPollutant.ozone, o3Conc);
      if (idx != null) {
        candidates.add((index: idx, pollutant: IqarPollutant.ozone));
      }
    }

    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => b.index.compareTo(a.index));
    return candidates.first;
  }

  static double? _max8hOrPeak(List<double> samples) {
    if (samples.isEmpty) return null;
    if (samples.length < 8) {
      return samples.reduce(math.max);
    }
    var windowSum = 0.0;
    for (var i = 0; i < 8; i++) {
      windowSum += samples[i];
    }
    var best = windowSum / 8;
    for (var i = 8; i < samples.length; i++) {
      windowSum += samples[i] - samples[i - 8];
      final avg = windowSum / 8;
      if (avg > best) best = avg;
    }
    return best;
  }
}
