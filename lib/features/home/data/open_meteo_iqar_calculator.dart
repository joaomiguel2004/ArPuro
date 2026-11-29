import '../domain/air_quality.dart';

enum _Pollutant {
  pm10,
  pm25,
  ozone,
  carbonMonoxide,
  nitrogenDioxide,
  sulphurDioxide,
}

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

class _Breakpoint {
  final double concentrationStart;
  final double concentrationEnd;
  final int indexStart;
  final int indexEnd;

  const _Breakpoint(
    this.concentrationStart,
    this.concentrationEnd,
    this.indexStart,
    this.indexEnd,
  );
}

class _Subindex {
  final int index;
  final _Pollutant pollutant;

  const _Subindex(this.index, this.pollutant);
}

class _CalculatedIndex {
  final int index;
  final _Pollutant pollutant;
  final DateTime observedAt;

  const _CalculatedIndex(this.index, this.pollutant, this.observedAt);
}

typedef _ValueSelector = double? Function(_HourlySample sample);

const Map<_Pollutant, List<_Breakpoint>> _breakpoints = {
  _Pollutant.pm10: [
    _Breakpoint(0, 45, 0, 40),
    _Breakpoint(46, 100, 41, 80),
    _Breakpoint(101, 150, 81, 120),
    _Breakpoint(151, 250, 121, 200),
    _Breakpoint(251, 600, 201, 400),
  ],
  _Pollutant.pm25: [
    _Breakpoint(0, 15, 0, 40),
    _Breakpoint(16, 50, 41, 80),
    _Breakpoint(51, 75, 81, 120),
    _Breakpoint(76, 125, 121, 200),
    _Breakpoint(126, 300, 201, 400),
  ],
  _Pollutant.ozone: [
    _Breakpoint(0, 100, 0, 40),
    _Breakpoint(101, 130, 41, 80),
    _Breakpoint(131, 160, 81, 120),
    _Breakpoint(161, 200, 121, 200),
    _Breakpoint(201, 800, 201, 400),
  ],
  _Pollutant.carbonMonoxide: [
    _Breakpoint(0, 9, 0, 40),
    _Breakpoint(9.1, 11, 41, 80),
    _Breakpoint(11.1, 13, 81, 120),
    _Breakpoint(13.1, 15, 121, 200),
    _Breakpoint(15.1, 50, 201, 400),
  ],
  _Pollutant.nitrogenDioxide: [
    _Breakpoint(0, 200, 0, 40),
    _Breakpoint(201, 240, 41, 80),
    _Breakpoint(241, 320, 81, 120),
    _Breakpoint(321, 1130, 121, 200),
    _Breakpoint(1131, 3750, 201, 400),
  ],
  _Pollutant.sulphurDioxide: [
    _Breakpoint(0, 40, 0, 40),
    _Breakpoint(41, 50, 41, 80),
    _Breakpoint(51, 125, 81, 120),
    _Breakpoint(126, 800, 121, 200),
    _Breakpoint(801, 2620, 201, 400),
  ],
};

const Map<_Pollutant, String> _pollutantLabels = {
  _Pollutant.pm10: 'MP10',
  _Pollutant.pm25: 'MP2,5',
  _Pollutant.ozone: 'Ozônio',
  _Pollutant.carbonMonoxide: 'Monóxido de carbono',
  _Pollutant.nitrogenDioxide: 'Dióxido de nitrogênio',
  _Pollutant.sulphurDioxide: 'Dióxido de enxofre',
};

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
    final time = _parseSampleTime(value, offsetSeconds);
    if (time == null) continue;
    try {
      samples.add(
        _HourlySample(
          time: time,
          pm10: _numberAt(pm10, index),
          pm25: _numberAt(pm25, index),
          carbonMonoxide: _numberAt(carbonMonoxide, index),
          nitrogenDioxide: _numberAt(nitrogenDioxide, index),
          sulphurDioxide: _numberAt(sulphurDioxide, index),
          ozone: _numberAt(ozone, index),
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
      'band': _bandForIndex(projection.index),
    });
  }

  final band = _bandForIndex(current.index);
  final risk = _riskForIndex(current.index);
  return {
    'index': current.index,
    'band': band,
    'bandDescription': _bandDescription(band),
    'risk': risk,
    'riskGuidance': _riskGuidance(risk),
    'dominantPollutant': _pollutantLabels[current.pollutant],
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

DateTime? _parseSampleTime(Object? value, int offsetSeconds) {
  if (value is num && value.isFinite) {
    return DateTime.fromMillisecondsSinceEpoch(
      (value * 1000).round(),
      isUtc: true,
    );
  }
  if (value is! String) return null;
  try {
    // Compatível com o formato ISO local caso a API não envie epoch Unix.
    return DateTime.parse('$value:00Z')
        .subtract(Duration(seconds: offsetSeconds));
  } on FormatException {
    return null;
  }
}

double? _numberAt(List<dynamic> values, int index) {
  if (index >= values.length || values[index] is! num) return null;
  final value = (values[index] as num).toDouble();
  return value.isFinite ? value : null;
}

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
  if (pm10 != null) _addSubindex(subindices, _Pollutant.pm10, pm10);

  final pm25 = _averageFor(samples, target, 24, (sample) => sample.pm25);
  if (pm25 != null) _addSubindex(subindices, _Pollutant.pm25, pm25);

  // O3 e CO usam a maior média móvel de 8 h nas 24 h anteriores.
  final ozone = _maximumRollingAverageFor(
    samples,
    target,
    24,
    8,
    (sample) => sample.ozone,
  );
  if (ozone != null) _addSubindex(subindices, _Pollutant.ozone, ozone);

  final carbonMonoxide = _maximumRollingAverageFor(
    samples,
    target,
    24,
    8,
    (sample) => sample.carbonMonoxide,
  );
  if (carbonMonoxide != null) {
    // O Open-Meteo retorna CO em µg/m³; a tabela do IQAr usa ppm.
    _addSubindex(subindices, _Pollutant.carbonMonoxide, carbonMonoxide / 1145);
  }

  final nitrogenDioxide = _maximumFor(
    samples,
    target,
    24,
    (sample) => sample.nitrogenDioxide,
  );
  if (nitrogenDioxide != null) {
    _addSubindex(subindices, _Pollutant.nitrogenDioxide, nitrogenDioxide);
  }

  final sulphurDioxide = _averageFor(
    samples,
    target,
    24,
    (sample) => sample.sulphurDioxide,
  );
  if (sulphurDioxide != null) {
    _addSubindex(subindices, _Pollutant.sulphurDioxide, sulphurDioxide);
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
    if (value == null) return null;
    values.add(value);
  }
  if (values.length != hours) return null;
  return values.reduce((sum, value) => sum + value) / hours;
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
  _Pollutant pollutant,
  double rawConcentration,
) {
  final index = _indexFor(pollutant, rawConcentration);
  if (index != null) result.add(_Subindex(index, pollutant));
}

int? _indexFor(_Pollutant pollutant, double rawConcentration) {
  if (!rawConcentration.isFinite || rawConcentration < 0) return null;
  final concentration = _roundConcentration(
    rawConcentration,
    oneDecimal: pollutant == _Pollutant.carbonMonoxide,
  );
  final ranges = _breakpoints[pollutant]!;
  if (concentration > ranges.last.concentrationEnd) return 400;

  for (final range in ranges) {
    if (concentration < range.concentrationStart ||
        concentration > range.concentrationEnd) {
      continue;
    }
    final interpolated =
        range.indexStart +
        ((range.indexEnd - range.indexStart) /
                (range.concentrationEnd - range.concentrationStart)) *
            (concentration - range.concentrationStart);
    return _roundHalfToEven(interpolated).clamp(0, 400);
  }
  return null;
}

double _roundConcentration(double value, {required bool oneDecimal}) {
  return oneDecimal
      ? _roundHalfToEven(value * 10) / 10
      : _roundHalfToEven(value).toDouble();
}

int _roundHalfToEven(double value) {
  final lower = value.floor();
  final fraction = value - lower;
  if ((fraction - 0.5).abs() < 1e-9) {
    return lower.isEven ? lower : lower + 1;
  }
  return value.round();
}

String _bandForIndex(int index) {
  if (index <= 40) return AirQualityBand.good.name;
  if (index <= 80) return AirQualityBand.moderate.name;
  if (index <= 120) return AirQualityBand.poor.name;
  if (index <= 200) return AirQualityBand.veryPoor.name;
  return AirQualityBand.severe.name;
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
  _Pollutant pollutant,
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
          '${_pollutantLabels[pollutant]} determinou o maior subíndice do IQAr ($index) nesta estimativa.',
    },
  ];
}
