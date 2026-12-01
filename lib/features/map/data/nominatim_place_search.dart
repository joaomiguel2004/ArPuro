import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../domain/map_place.dart';

/// Busca de bairros e cidades pelo Nominatim, o geocodificador gratuito do
/// OpenStreetMap (https://operations.osmfoundation.org/policies/nominatim/).
///
/// A política pede no máximo 1 requisição por segundo e proíbe busca a cada
/// tecla, por isso só buscamos quando o usuário confirma a pesquisa.
class NominatimPlaceSearch implements PlaceSearchDataSource {
  static const _endpoint = 'https://nominatim.openstreetmap.org/search';
  static const _minInterval = Duration(seconds: 1);
  static const _timeout = Duration(seconds: 10);

  final http.Client _client;
  DateTime? _lastRequest;

  NominatimPlaceSearch(this._client);

  @override
  Future<List<MapPlace>> search(
    String query, {
    required double nearLatitude,
    required double nearLongitude,
  }) async {
    final trimmed = query.trim();
    if (trimmed.length < 3) return const [];

    final last = _lastRequest;
    if (last != null) {
      final wait = _minInterval - DateTime.now().difference(last);
      if (wait > Duration.zero) await Future<void>.delayed(wait);
    }
    _lastRequest = DateTime.now();

    // Caixa de ~110 km em volta do usuário só para priorizar resultados
    // próximos (bounded=0). Uma casa decimal não revela a posição exata.
    double round(double v) => (v * 10).round() / 10;
    final lat = round(nearLatitude);
    final lng = round(nearLongitude);
    final uri = Uri.parse(_endpoint).replace(
      queryParameters: {
        'q': trimmed,
        'format': 'jsonv2',
        'countrycodes': 'br',
        'limit': '5',
        'accept-language': 'pt-BR',
        'viewbox': '${lng - 0.5},${lat + 0.5},${lng + 0.5},${lat - 0.5}',
        'bounded': '0',
      },
    );
    final response = await _client
        .get(
          uri,
          // No navegador o User-Agent é do browser (e o Referer identifica
          // o app); nos aparelhos, identificamos o app como pede a política.
          headers: kIsWeb
              ? null
              : const {'User-Agent': 'ArPuro/1.0 (projeto-academico-ufs)'},
        )
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw http.ClientException('Nominatim respondeu ${response.statusCode}');
    }
    return parseNominatimResults(jsonDecode(utf8.decode(response.bodyBytes)));
  }
}

/// Converte a resposta `jsonv2` do Nominatim, ignorando itens inválidos.
List<MapPlace> parseNominatimResults(Object? json) {
  if (json is! List) return const [];
  final places = <MapPlace>[];
  for (final item in json) {
    if (item is! Map) continue;
    final lat = double.tryParse('${item['lat']}');
    final lng = double.tryParse('${item['lon']}');
    final displayName = item['display_name'];
    if (lat == null || lng == null || displayName is! String) continue;

    final parts = displayName
        .split(',')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    final rawName = item['name'];
    final name = rawName is String && rawName.isNotEmpty
        ? rawName
        : (parts.isEmpty ? displayName : parts.first);
    // Sem país, região e CEP: "Jardins, Aracaju, Sergipe".
    final context = parts
        .skip(1)
        .where(
          (p) =>
              p != 'Brasil' &&
              !p.startsWith('Região ') &&
              !RegExp(r'^\d{5}-?\d{3}$').hasMatch(p),
        )
        .take(3)
        .join(', ');
    places.add(
      MapPlace(name: name, subtitle: context, latitude: lat, longitude: lng),
    );
  }
  return places;
}
