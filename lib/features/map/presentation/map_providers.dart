import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../report/presentation/report_providers.dart';
import '../data/open_meteo_wind_data_source.dart';
import '../domain/wind.dart';

/// Endereço dos tiles do OpenStreetMap. Trocar de provedor (MapTiler,
/// Stadia...) é só mudar esta URL.
const osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// Identificação exigida pela política de uso do OpenStreetMap
/// (https://operations.osmfoundation.org/policies/tiles/).
const osmUserAgentPackageName = 'com.example.arpuro';

/// Liga o download dos tiles. Os testes desligam para rodar sem rede.
final mapTilesEnabledProvider = Provider<bool>((ref) => true);

final windHttpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final windDataSourceProvider = Provider<WindDataSource>(
  (ref) => OpenMeteoWindDataSource(ref.watch(windHttpClientProvider)),
);

/// Vento na posição do mapa. Atualiza a cada 15 minutos enquanto o mapa
/// estiver aberto (a Open-Meteo atualiza o dado nesse intervalo).
final windProvider = FutureProvider.autoDispose<WindReading>((ref) async {
  final center = ref.watch(
    mapCenterProvider.select(
      // Arredonda para não refazer a busca a cada pequeno ajuste do GPS.
      (c) => (
        lat: (c.latitude * 100).round() / 100,
        lng: (c.longitude * 100).round() / 100,
      ),
    ),
  );
  final timer = Timer(const Duration(minutes: 15), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref
      .watch(windDataSourceProvider)
      .fetchCurrent(latitude: center.lat, longitude: center.lng);
});
