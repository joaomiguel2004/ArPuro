import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../data/geolocator_precise_location.dart';
import '../data/nominatim_place_search.dart';
import '../domain/map_place.dart';

final preciseLocationSourceProvider = Provider<PreciseLocationSource>(
  (ref) => const GeolocatorPreciseLocation(),
);

/// Posição precisa do usuário para o mapa. Só é pedida quando o mapa abre
/// (ou ao tocar em "Centralizar"); `null` se o aparelho não responder.
final mapUserPositionProvider = FutureProvider<UserPosition?>(
  (ref) => ref.watch(preciseLocationSourceProvider).current(),
);

final mapHttpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final placeSearchDataSourceProvider = Provider<PlaceSearchDataSource>(
  (ref) => NominatimPlaceSearch(ref.watch(mapHttpClientProvider)),
);
