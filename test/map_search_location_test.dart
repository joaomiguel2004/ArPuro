import 'package:arpuro/features/home/presentation/home_screen.dart';
import 'package:arpuro/features/map/data/nominatim_place_search.dart';
import 'package:arpuro/features/map/domain/map_place.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_app.dart';

Future<void> _openMap(WidgetTester tester) async {
  await tester.tap(find.text('Mapa'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Busca um bairro, mostra o resultado e leva o card até ele', (
    WidgetTester tester,
  ) async {
    final search = FakePlaceSearch();
    await tester.pumpWidget(testApp(const HomeScreen(), placeSearch: search));
    await tester.pumpAndSettle();
    await _openMap(tester);

    // Digitar não esconde os focos (antes filtrava tudo pelo texto).
    await tester.enterText(find.byType(TextField), 'Jardins');
    await tester.pump();
    expect(find.text('Foco de fumaça a 800 m.'), findsOneWidget);
    expect(search.queries, isEmpty);

    // Confirmar a busca consulta o geocodificador e lista o lugar.
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(search.queries, ['Jardins']);
    expect(find.text('Aracaju, Sergipe'), findsOneWidget);

    await tester.tap(find.text('Aracaju, Sergipe'));
    await tester.pumpAndSettle();
    expect(find.text('Atenção em Jardins'), findsOneWidget);
    expect(find.text('Foco de fumaça a até 3 km de Jardins.'), findsOneWidget);
    expect(find.byIcon(Icons.location_on), findsOneWidget);

    // Limpar volta ao resumo da região do usuário.
    await tester.tap(find.byTooltip('Limpar busca'));
    await tester.pumpAndSettle();
    expect(find.text('Atenção na Região'), findsOneWidget);
  });

  testWidgets('Avisa quando nenhum lugar é encontrado', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(testApp(const HomeScreen()));
    await tester.pumpAndSettle();
    await _openMap(tester);

    await tester.enterText(find.byType(TextField), 'Lugar inexistente');
    await tester.pump();
    await tester.tap(find.byTooltip('Buscar'));
    await tester.pumpAndSettle();
    expect(
      find.text('Nenhum lugar encontrado para "Lugar inexistente".'),
      findsOneWidget,
    );
  });

  testWidgets('Posição de baixa precisão mostra aviso de localização aproximada', (
    WidgetTester tester,
  ) async {
    final gps = FakePreciseLocation(
      UserPosition(
        latitude: testLocation.latitude,
        longitude: testLocation.longitude,
        accuracyMeters: 2400,
      ),
    );
    await tester.pumpWidget(testApp(const HomeScreen(), preciseLocation: gps));
    await tester.pumpAndSettle();
    await _openMap(tester);
    expect(
      find.text(
        'Localização aproximada (± 2,4 km). Ative o GPS para precisão.',
      ),
      findsOneWidget,
    );

    // Com GPS preciso, o aviso some ao centralizar de novo.
    gps.position = UserPosition(
      latitude: testLocation.latitude,
      longitude: testLocation.longitude,
      accuracyMeters: 15,
    );
    await tester.tap(find.byTooltip('Centralizar na minha localização'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Localização aproximada'), findsNothing);
  });

  test('Lê a resposta do Nominatim com nome curto e contexto sem país/CEP', () {
    final places = parseNominatimResults([
      {
        'name': 'Jardins',
        'lat': '-10.9446878',
        'lon': '-37.0564271',
        'display_name': 'Jardins, Aracaju, Sergipe, Região Nordeste, Brasil',
      },
      {
        'name': '',
        'lat': '-10.94',
        'lon': '-37.06',
        'display_name':
            'Avenida Marieta Leite, Grageru, Aracaju, Sergipe, 49027-010, Brasil',
      },
      {'lat': 'x', 'lon': '-37', 'display_name': 'inválido'},
    ]);
    expect(places, hasLength(2));
    expect(places[0].name, 'Jardins');
    expect(places[0].subtitle, 'Aracaju, Sergipe');
    expect(places[0].latitude, closeTo(-10.9447, 0.0001));
    expect(places[1].name, 'Avenida Marieta Leite');
    expect(places[1].subtitle, 'Grageru, Aracaju, Sergipe');
  });
}
