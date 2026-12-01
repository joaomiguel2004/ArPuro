import '../../../core/utils/conama_iqar.dart';
import '../domain/air_quality.dart';

class _HourlySample {
  final DateTime time;
  final double? pm10;
  final double? pm25;
  final double? carbonMonoxide;
  final double? nitrogenDioxide;
  final double? sulphurDioxide;
  final double? ozone;

  const _HourlySample({
    required this.time,
    required this.pm10,
    required this.pm25,
    required this.carbonMonoxide,
    required this.nitrogenDioxide,
    required this.sulphurDioxide,
    required this.ozone,
  });
}

class _Subindex {
  final int index;
  final IqarPollutant pollutant;

  const _Subindex(this.index, this.pollutant);
}

class _CalculatedIndex {
  final int index;
  final IqarPollutant pollutant;
  final DateTime observedAt;

  const _CalculatedIndex(this.index, this.pollutant, this.observedAt);
}

typedef _ValueSelector = double? Function(_HourlySample sample);

/// Calcula o IQAr brasileiro a partir da resposta horária do Open-Meteo.
Map<String, dynamic> calculateOpenMeteoIqar(Map<String, dynamic> payload) {
  final hourly = payload['hourly'];
  if (hourly is! Map<String, dynamic>) {
    throw const FormatException('O Open-Meteo não retornou dados horários.');
  }

  final times = _asList(hourly['time']);
  final pm10 = _asList(hourly['pm10']);
  final pm25 = _asList(hourly['pm2_5']);
  final carbonMonoxide = _asList(hourly['carbon_monoxide']);
  final nitrogenDioxide = _asList(hourly['nitrogen_dioxide']);
  final sulphurDioxide = _asList(hourly['sulphur_dioxide']);
  final ozone = _asList(hourly['ozone']);
  final offsetValue = payload['utc_offset_seconds'];
  final offsetSeconds = offsetValue is num ? offsetValue.round() : 0;

  final samples = <_HourlySample>[];
  for (var index = 0; index < times.length; index++) {
    final value = times[index];
    final time = parseOpenMeteoTime(value, offsetSeconds);
    if (time == null) continue;
    try {
      samples.add(
        _HourlySample(
          time: time,
          pm10: openMeteoNumberAt(pm10, index),
          pm25: openMeteoNumberAt(pm25, index),
          carbonMonoxide: openMeteoNumberAt(carbonMonoxide, index),
          nitrogenDioxide: openMeteoNumberAt(nitrogenDioxide, index),
          sulphurDioxide: openMeteoNumberAt(sulphurDioxide, index),
          ozone: openMeteoNumberAt(ozone, index),
        ),
      );
    } on FormatException {
      continue;
    }
  }
  samples.sort((a, b) => a.time.compareTo(b.time));
  if (samples.isEmpty) {
    throw const FormatException('O Open-Meteo não retornou horas válidas.');
  }

  final now = DateTime.now().toUtc();
  final currentTarget = _latestSampleAtOrBefore(samples, now);
  if (currentTarget == null) {
    throw const FormatException('Não há dados atuais do Open-Meteo.');
  }
  final current = _calculateAt(samples, currentTarget);
  if (current == null) {
    throw const FormatException(
      'Não há dados suficientes para calcular o IQAr.',
    );
  }

  final forecast = <Map<String, dynamic>>[];
  for (final hoursAhead in [3, 6, 9, 12]) {
    final target = currentTarget.add(Duration(hours: hoursAhead));
    final projection = _calculateAt(samples, target);
    if (projection == null) continue;
    // Evita repetir a última hora disponível quando a projeção passa do horizonte.
    if (projection.observedAt.difference(target).abs() >
        const Duration(minutes: 30)) {
      continue;
    }
    forecast.add({
      'time': projection.observedAt.toIso8601String(),
      'index': projection.index,
      'band': iqarBandForIndex(projection.index).name,
    });
  }

  final band = iqarBandForIndex(current.index).name;
  final risk = _riskForIndex(current.index);
  return {
    'index': current.index,
    'band': band,
    'bandDescription': _bandDescription(band),
    'risk': risk,
    'riskGuidance': _riskGuidance(risk),
    'dominantPollutant': current.pollutant.label,
    'observedAt': current.observedAt.toIso8601String(),
    'updatedAt': now.toIso8601String(),
    'isStale': now.difference(current.observedAt) > const Duration(hours: 2),
    'sourceLabel': 'Open-Meteo.com · modelo CAMS ENSEMBLE',
    'forecast': forecast,
    'recommendations': _recommendationsFor(
      band,
      current.pollutant,
      current.index,
    ),
  };
}

List<dynamic> _asList(Object? value) => value is List ? value : const [];

DateTime? _latestSampleAtOrBefore(
  List<_HourlySample> samples,
  DateTime target,
) {
  for (var index = samples.length - 1; index >= 0; index--) {
    if (!samples[index].time.isAfter(target)) return samples[index].time;
  }
  return null;
}

_CalculatedIndex? _calculateAt(List<_HourlySample> samples, DateTime target) {
  final subindices = <_Subindex>[];

  final pm10 = _averageFor(samples, target, 24, (sample) => sample.pm10);
  if (pm10 != null) _addSubindex(subindices, IqarPollutant.pm10, pm10);

  final pm25 = _averageFor(samples, target, 24, (sample) => sample.pm25);
  if (pm25 != null) _addSubindex(subindices, IqarPollutant.pm25, pm25);

  // O3 e CO usam a maior média móvel de 8 h nas 24 h anteriores.
  final ozone = _maximumRollingAverageFor(
    samples,
    target,
    24,
    8,
    (sample) => sample.ozone,
  );
  if (ozone != null) _addSubindex(subindices, IqarPollutant.ozone, ozone);

  final carbonMonoxide = _maximumRollingAverageFor(
    samples,
    target,
    24,
    8,
    (sample) => sample.carbonMonoxide,
  );
  if (carbonMonoxide != null) {
    // O Open-Meteo retorna CO em µg/m³; a tabela do IQAr usa ppm.
    _addSubindex(
      subindices,
      IqarPollutant.carbonMonoxide,
      carbonMonoxide / 1145,
    );
  }

  final nitrogenDioxide = _maximumFor(
    samples,
    target,
    24,
    (sample) => sample.nitrogenDioxide,
  );
  if (nitrogenDioxide != null) {
    _addSubindex(subindices, IqarPollutant.nitrogenDioxide, nitrogenDioxide);
  }

  final sulphurDioxide = _averageFor(
    samples,
    target,
    24,
    (sample) => sample.sulphurDioxide,
  );
  if (sulphurDioxide != null) {
    _addSubindex(subindices, IqarPollutant.sulphurDioxide, sulphurDioxide);
  }

  if (subindices.isEmpty) return null;
  subindices.sort((a, b) => b.index.compareTo(a.index));
  final observedAt = _latestSampleAtOrBefore(samples, target);
  if (observedAt == null) return null;
  return _CalculatedIndex(
    subindices.first.index,
    subindices.first.pollutant,
    observedAt,
  );
}

double? _averageFor(
  List<_HourlySample> samples,
  DateTime target,
  int hours,
  _ValueSelector select,
) {
  final start = target.subtract(Duration(hours: hours));
  final values = <double>[];
  for (final sample in samples) {
    if (!sample.time.isAfter(start) || sample.time.isAfter(target)) continue;
    final value = select(sample);
    if (value != null) {
      values.add(value);
    }
  }
  // Critério mínimo de representatividade horária (CONAMA: >= 2/3 das horas).
  final minSamples = (hours * 2 / 3).ceil();
  if (values.isEmpty || values.length < minSamples) return null;
  return values.reduce((sum, value) => sum + value) / values.length;
}

double? _maximumRollingAverageFor(
  List<_HourlySample> samples,
  DateTime target,
  int windowHours,
  int averageHours,
  _ValueSelector select,
) {
  final start = target.subtract(Duration(hours: windowHours));
  double? maximum;
  for (final sample in samples) {
    if (sample.time.isBefore(start) || sample.time.isAfter(target)) continue;
    final average = _averageFor(samples, sample.time, averageHours, select);
    if (average != null && (maximum == null || average > maximum)) {
      maximum = average;
    }
  }
  return maximum;
}

double? _maximumFor(
  List<_HourlySample> samples,
  DateTime target,
  int hours,
  _ValueSelector select,
) {
  final start = target.subtract(Duration(hours: hours));
  double? maximum;
  for (final sample in samples) {
    if (!sample.time.isAfter(start) || sample.time.isAfter(target)) continue;
    final value = select(sample);
    if (value != null && (maximum == null || value > maximum)) maximum = value;
  }
  return maximum;
}

void _addSubindex(
  List<_Subindex> result,
  IqarPollutant pollutant,
  double rawConcentration,
) {
  final index = computeConamaSubindex(pollutant, rawConcentration);
  if (index != null) result.add(_Subindex(index, pollutant));
}

String _riskForIndex(int index) {
  if (index <= 40) return RespiratoryRisk.low.name;
  if (index <= 80) return RespiratoryRisk.moderate.name;
  if (index <= 120) return RespiratoryRisk.high.name;
  return RespiratoryRisk.critical.name;
}

String _bandDescription(String band) => switch (band) {
  'good' => 'Ar limpo hoje. Seguro para todos os grupos sensíveis.',
  'moderate' => 'Grupos sensíveis podem apresentar tosse seca e cansaço.',
  'poor' => 'Toda a população pode apresentar sintomas; grupos sensíveis podem ter efeitos mais sérios.',
  'veryPoor' => 'Toda a população pode apresentar agravamento dos sintomas; grupos sensíveis podem ter efeitos ainda mais graves.',
  _ => 'Há risco de manifestações graves de doenças respiratórias e cardiovasculares, especialmente para grupos sensíveis.',
};

String _riskGuidance(String risk) => switch (risk) {
  'low' =>
    'Mantenha os cuidados habituais e acompanhe as atualizações do índice.',
  'moderate' =>
    'Pessoas sensíveis devem observar sintomas como tosse seca e cansaço.',
  'high' => 'Reduza a exposição prolongada ao ar livre e fique atento a sintomas respiratórios.',
  _ => 'Evite atividades ao ar livre e siga as orientações das autoridades de saúde.',
};

List<Map<String, String>> _recommendationsFor(
  String band,
  IqarPollutant pollutant,
  int index,
) {
  final activity = switch (band) {
    'good' =>
      'As condições são favoráveis às atividades habituais ao ar livre.',
    'moderate' =>
      'Considere reduzir esforço prolongado ao ar livre se houver desconforto.',
    'poor' => 'Reduza o esforço prolongado ao ar livre; pessoas sensíveis devem limitar a exposição.',
    'veryPoor' => 'Evite atividades prolongadas ao ar livre e reduza a exposição à poluição.',
    _ => 'Evite atividades ao ar livre e acompanhe os alertas das autoridades locais.',
  };
  final sensitiveGroups = switch (band) {
    'good' =>
      'Não são esperados efeitos relevantes à saúde nesta faixa do IQAr.',
    'moderate' => 'Crianças, idosos e pessoas com doenças respiratórias ou cardíacas podem sentir tosse seca e cansaço.',
    'poor' => 'Grupos sensíveis podem apresentar efeitos mais sérios; procure orientação de saúde se os sintomas piorarem.',
    'veryPoor' => 'Grupos sensíveis devem reduzir a exposição; procure atendimento se houver falta de ar ou piora dos sintomas.',
    _ => 'Grupos sensíveis têm maior risco de efeitos graves; siga orientações das autoridades de saúde.',
  };

  return [
    {
      'category': 'activity',
      'title': 'Atividades ao ar livre',
      'description': activity,
    },
    {
      'category': 'sensitive_groups',
      'title': 'Grupos sensíveis',
      'description': sensitiveGroups,
    },
    {
      'category': 'pollutant',
      'title': 'Poluente com maior subíndice',
      'description':
          '${pollutant.label} determinou o maior subíndice do IQAr ($index) nesta estimativa.',
    },
  ];
}
