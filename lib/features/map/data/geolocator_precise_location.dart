import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../domain/map_place.dart';

/// Posição de alta precisão (GPS quando disponível) para centralizar o mapa.
///
/// A Home pede a posição em baixa precisão (basta a região para o índice do
/// ar); no mapa a diferença de centenas de metros importa.
class GeolocatorPreciseLocation implements PreciseLocationSource {
  static const _timeout = Duration(seconds: 12);

  const GeolocatorPreciseLocation();

  @override
  Future<UserPosition?> current() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return null;
      }
      if (!kIsWeb && !await Geolocator.isLocationServiceEnabled()) {
        return null;
      }
      final position = await Geolocator.getCurrentPosition(
        // No navegador o `timeLimit` do geolocator_web é enviado em unidade
        // errada; o limite de tempo é aplicado abaixo, em Dart.
        locationSettings: kIsWeb
            ? WebSettings(
                accuracy: LocationAccuracy.high,
                maximumAge: Duration.zero,
              )
            : const LocationSettings(accuracy: LocationAccuracy.high),
      ).timeout(_timeout);
      return UserPosition(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy > 0 ? position.accuracy : null,
      );
    } catch (_) {
      return null;
    }
  }
}
