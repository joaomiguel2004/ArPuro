import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home/data/air_quality_repository.dart';
import '../../home/domain/air_quality.dart';
import '../../home/domain/home_location.dart';
import '../../home/presentation/home_providers.dart';

typedef RegionQuery = ({double latitude, double longitude, String label});

/// IQAr de uma região da comparação. Consulta o Open-Meteo com o mesmo
/// timeout de 10 s da Home, mas sem o cache dela, para não trocar o último
/// índice salvo da localização principal.
final regionAirQualityProvider = FutureProvider.autoDispose
    .family<HomeAirQuality, RegionQuery>((ref, query) {
      final repository = CachedAirQualityRepository(
        ref.watch(airQualityDataSourceProvider),
      );
      return repository.getCurrent(
        HomeLocation(
          latitude: query.latitude,
          longitude: query.longitude,
          isLastKnown: false,
          positionTime: null,
          customLabel: query.label,
        ),
      );
    });
