import 'package:arpuro/features/map/data/open_meteo_wind_data_source.dart';
import 'package:arpuro/features/map/domain/wind.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Lê o vento atual da resposta da Open-Meteo', () {
    final wind = parseOpenMeteoWind({
      'current': {
        'time': '2026-11-30T15:15',
        'wind_speed_10m': 15.0,
        'wind_direction_10m': 128,
      },
    });
    expect(wind.speedKmh, 15);
    expect(wind.fromDegrees, 128);
    expect(wind.fromLabel, 'SE');
    // A fumaça vai para o lado oposto de onde o vento vem.
    expect(wind.towardDegrees, 308);
  });

  test('Converte graus no ponto cardeal em português', () {
    WindReading at(double degrees) => WindReading(
      speedKmh: 10,
      fromDegrees: degrees,
      observedAt: DateTime(2026),
    );
    expect(at(0).fromLabel, 'N');
    expect(at(350).fromLabel, 'N');
    expect(at(45).fromLabel, 'NE');
    expect(at(90).fromLabel, 'L');
    expect(at(200).fromLabel, 'S');
    expect(at(225).fromLabel, 'SO');
    expect(at(270).fromLabel, 'O');
    expect(at(315).fromLabel, 'NO');
  });

  test('Resposta sem vento gera erro em vez de valor inventado', () {
    expect(() => parseOpenMeteoWind({'current': {}}), throwsFormatException);
  });
}
