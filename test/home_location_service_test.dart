import 'dart:async';

import 'package:arpuro/features/home/data/home_location_service.dart';
import 'package:arpuro/features/home/domain/home_location.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

Position _fakePosition(double lat, double lng) => Position(
  longitude: lng,
  latitude: lat,
  timestamp: DateTime(2026, 11, 28, 22, 18),
  accuracy: 10,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

class _FakeGeolocator extends GeolocatorPlatform {
  LocationPermission permission;
  int requestPermissionCalls = 0;
  int getCurrentPositionCalls = 0;
  final Future<Position> Function(int attempt, _FakeGeolocator self) onGetPos;

  _FakeGeolocator({required this.permission, required this.onGetPos});

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    requestPermissionCalls++;
    return permission;
  }

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) {
    getCurrentPositionCalls++;
    return onGetPos(getCurrentPositionCalls, this);
  }
}

void main() {
  late GeolocatorPlatform originalPlatform;

  setUp(() {
    originalPlatform = GeolocatorPlatform.instance;
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    GeolocatorPlatform.instance = originalPlatform;
  });

  test(
    'Web com permissão "denied" obtém posição em uma etapa sem chamar requestPermission',
    () async {
      final fake = _FakeGeolocator(
        permission: LocationPermission.denied,
        onGetPos: (_, self) async {
          self.permission = LocationPermission.whileInUse;
          return _fakePosition(-10.9472, -37.0731);
        },
      );
      GeolocatorPlatform.instance = fake;

      const service = HomeLocationService(isWeb: true);
      final location = await service.getLocation();

      expect(fake.requestPermissionCalls, 0);
      expect(fake.getCurrentPositionCalls, 1);
      expect(location.latitude, closeTo(-10.9472, 1e-6));
      expect(location.longitude, closeTo(-37.0731, 1e-6));
      expect(location.isLastKnown, isFalse);
    },
  );

  test(
    'Web tenta novamente automaticamente quando a permissão é concedida e a primeira leitura falha',
    () async {
      final fake = _FakeGeolocator(
        permission: LocationPermission.denied,
        onGetPos: (attempt, self) async {
          self.permission = LocationPermission.whileInUse;
          if (attempt == 1) {
            throw TimeoutException('primeira tentativa travou');
          }
          return _fakePosition(-10.95, -37.07);
        },
      );
      GeolocatorPlatform.instance = fake;

      const service = HomeLocationService(isWeb: true);
      final location = await service.getLocation();

      expect(fake.getCurrentPositionCalls, 2);
      expect(location.latitude, closeTo(-10.95, 1e-6));
      expect(location.isLastKnown, isFalse);
    },
  );

  test(
    'Web bloqueada pelo usuário lança LocationPermissionPermanentlyDeniedException',
    () async {
      final fake = _FakeGeolocator(
        permission: LocationPermission.denied,
        onGetPos: (_, self) async {
          self.permission = LocationPermission.deniedForever;
          throw const PermissionDeniedException('User denied Geolocation');
        },
      );
      GeolocatorPlatform.instance = fake;

      const service = HomeLocationService(isWeb: true);
      expect(
        service.getLocation(),
        throwsA(isA<LocationPermissionPermanentlyDeniedException>()),
      );
    },
  );
}
