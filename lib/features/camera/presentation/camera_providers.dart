import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/location_service.dart';
import '../domain/location_service.dart';

final cameraLocationServiceProvider = Provider<LocationService>(
  (ref) => const GeolocatorLocationService(),
);
