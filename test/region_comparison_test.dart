import 'package:arpuro/features/favorites/domain/favorite_place.dart';
import 'package:arpuro/features/favorites/domain/region_comparison.dart';
import 'package:arpuro/features/favorites/presentation/favorites_providers.dart';
import 'package:arpuro/features/favorites/presentation/region_comparison_screen.dart';
import 'package:arpuro/features/home/data/air_quality_repository.dart';
import 'package:arpuro/features/home/domain/air_quality.dart';
import 'package:arpuro/features/home/domain/home_location.dart';
import 'package:arpuro/features/home/presentation/home_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_app.dart';

RegionReading _region(String name, int? index, {bool failed = false}) =>
    RegionReading(
      id: name,
      name: name,
      reading: index == null ? null : fakeReading(index: index),
      failed: failed,
    );

/// Devolve um IQAr diferente para cada local; "Distrito Industrial" falha.
class _PerPlaceDataSource implements AirQualityDataSource {
  @override
  Future<HomeAirQuality> fetch(HomeLocation location) async {
    return switch (location.customLabel) {
      'Jardins' => fakeReading(index: 18),
      'Centro' => fakeReading(
        index: 95,
        band: AirQualityBand.poor,
        risk: RespiratoryRisk.high,
      ),
      'Distrito Industrial' => throw Exception('API fora do ar'),
      _ => fakeReading(index: 42, band: AirQualityBand.moderate),
    };
  }
}

class _FakeFavorites implements FavoritePlacesRepository {
  @override
  Future<List<FavoritePlace>> loadFavorites() async => [
    for (final (i, name) in const [
      'Centro',
      'Jardins',
      'Distrito Industrial',
    ].indexed)
      FavoritePlace(
        id: 'fav-$i',
        name: name,
        subtitle: '',
        latitude: -10.9 - i / 100,
        longitude: -37.0,
        addedAt: DateTime(2026, 12, 1),
      ),
  ];

  @override
  Future<void> saveFavorites(List<FavoritePlace> places) async {}
}

void main() {
  group('RegionComparison', () {
    test('ordena do menor para o maior IQAr e deixa sem leitura no fim', () {
      final comparison = RegionComparison([
        _region('Centro', 95),
        _region('Carregando', null),
        _region('Jardins', 18),
        _region('GPS', 42),
        _region('Falhou', null, failed: true),
      ]);

      expect(comparison.ranked.map((r) => r.name), [
        'Jardins',
        'GPS',
        'Centro',
        'Carregando',
        'Falhou',
      ]);
      expect(comparison.best!.name, 'Jardins');
      expect(comparison.worst!.name, 'Centro');
      expect(comparison.spread, 77);
      expect(comparison.scaleMax, 200);
      expect(comparison.ranked[3].isLoading, isTrue);
      expect(comparison.ranked[4].isLoading, isFalse);
    });

    test('precisa de ao menos duas leituras para apontar melhor e pior', () {
      final comparison = RegionComparison([
        _region('GPS', 230),
        _region('Carregando', null),
      ]);
      expect(comparison.best, isNull);
      expect(comparison.worst, isNull);
      expect(comparison.spread, 0);
      expect(comparison.scaleMax, 230);
    });
  });

  testWidgets(
    'Comparar regiões lista GPS e favoritos do melhor ao pior ar e tolera falha',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1080, 2280);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeLocationProvider.overrideWith((ref) async => testLocation),
            airQualityDataSourceProvider.overrideWithValue(
              _PerPlaceDataSource(),
            ),
            favoritePlacesRepositoryProvider.overrideWithValue(
              _FakeFavorites(),
            ),
          ],
          child: const MaterialApp(home: RegionComparisonScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1º  Jardins'), findsOneWidget);
      expect(find.text('2º  Sua localização'), findsOneWidget);
      expect(find.text('3º  Centro'), findsOneWidget);
      expect(
        find.text(
          'Melhor ar agora: Jardins. O IQAr em Centro está 77 pontos acima.',
        ),
        findsOneWidget,
      );
      expect(find.text('Risco Alto'), findsOneWidget);
      // A região que falhou aparece no fim, sem derrubar a tela.
      expect(find.text('Distrito Industrial'), findsOneWidget);
      expect(
        find.text('Sem dados agora. Verifique a conexão e tente de novo.'),
        findsOneWidget,
      );
    },
  );
}
