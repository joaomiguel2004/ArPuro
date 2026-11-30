import '../../features/home/domain/air_quality.dart';

enum IqarPollutant {
  pm10('MP10'),
  pm25('MP2,5'),
  ozone('Ozônio'),
  carbonMonoxide('Monóxido de carbono'),
  nitrogenDioxide('Dióxido de nitrogênio'),
  sulphurDioxide('Dióxido de enxofre');

  final String label;
  const IqarPollutant(this.label);
}

class IqarBreakpoint {
  final double concentrationStart;
  final double concentrationEnd;
  final int indexStart;
  final int indexEnd;

  const IqarBreakpoint(
    this.concentrationStart,
    this.concentrationEnd,
    this.indexStart,
    this.indexEnd,
  );
}

const Map<IqarPollutant, List<IqarBreakpoint>> conamaIqarBreakpoints = {
  IqarPollutant.pm10: [
    IqarBreakpoint(0, 45, 0, 40),
    IqarBreakpoint(46, 100, 41, 80),
    IqarBreakpoint(101, 150, 81, 120),
    IqarBreakpoint(151, 250, 121, 200),
    IqarBreakpoint(251, 600, 201, 400),
  ],
  IqarPollutant.pm25: [
    IqarBreakpoint(0, 15, 0, 40),
    IqarBreakpoint(16, 50, 41, 80),
    IqarBreakpoint(51, 75, 81, 120),
    IqarBreakpoint(76, 125, 121, 200),
    IqarBreakpoint(126, 300, 201, 400),
  ],
  IqarPollutant.ozone: [
    IqarBreakpoint(0, 100, 0, 40),
    IqarBreakpoint(101, 130, 41, 80),
    IqarBreakpoint(131, 160, 81, 120),
    IqarBreakpoint(161, 200, 121, 200),
    IqarBreakpoint(201, 800, 201, 400),
  ],
  IqarPollutant.carbonMonoxide: [
    IqarBreakpoint(0, 9, 0, 40),
    IqarBreakpoint(9.1, 11, 41, 80),
    IqarBreakpoint(11.1, 13, 81, 120),
    IqarBreakpoint(13.1, 15, 121, 200),
    IqarBreakpoint(15.1, 50, 201, 400),
  ],
  IqarPollutant.nitrogenDioxide: [
    IqarBreakpoint(0, 200, 0, 40),
    IqarBreakpoint(201, 240, 41, 80),
    IqarBreakpoint(241, 320, 81, 120),
    IqarBreakpoint(321, 1130, 121, 200),
    IqarBreakpoint(1131, 3750, 201, 400),
  ],
  IqarPollutant.sulphurDioxide: [
    IqarBreakpoint(0, 40, 0, 40),
    IqarBreakpoint(41, 50, 41, 80),
    IqarBreakpoint(51, 125, 81, 120),
    IqarBreakpoint(126, 800, 121, 200),
    IqarBreakpoint(801, 2620, 201, 400),
  ],
};

int? computeConamaSubindex(IqarPollutant pollutant, double rawConcentration) {
  if (!rawConcentration.isFinite || rawConcentration < 0) return null;
  final concentration = _roundConcentration(
    rawConcentration,
    oneDecimal: pollutant == IqarPollutant.carbonMonoxide,
  );
  final ranges = conamaIqarBreakpoints[pollutant]!;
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

AirQualityBand iqarBandForIndex(int index) {
  if (index <= 40) return AirQualityBand.good;
  if (index <= 80) return AirQualityBand.moderate;
  if (index <= 120) return AirQualityBand.poor;
  if (index <= 200) return AirQualityBand.veryPoor;
  return AirQualityBand.severe;
}

DateTime? parseOpenMeteoTime(Object? value, int offsetSeconds) {
  if (value is num && value.isFinite) {
    return DateTime.fromMillisecondsSinceEpoch(
      (value * 1000).round(),
      isUtc: true,
    );
  }
  if (value is! String) return null;
  try {
    return DateTime.parse('$value:00Z')
        .subtract(Duration(seconds: offsetSeconds));
  } on FormatException {
    return null;
  }
}

double? openMeteoNumberAt(List<dynamic> values, int index) {
  if (index >= values.length || values[index] is! num) return null;
  final value = (values[index] as num).toDouble();
  return value.isFinite ? value : null;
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
