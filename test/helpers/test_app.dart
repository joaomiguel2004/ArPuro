import 'dart:async';

import 'package:arpuro/core/auth/anonymous_auth_service.dart';
import 'package:arpuro/core/network/connectivity_provider.dart';
import 'package:arpuro/features/report/data/report_repository.dart';
import 'package:arpuro/features/report/domain/pollution_report.dart';
import 'package:arpuro/features/report/domain/report_models.dart';
import 'package:arpuro/features/report/presentation/report_providers.dart';
import 'package:arpuro/features/home/data/air_quality_repository.dart';
import 'package:arpuro/features/home/data/home_location_service.dart';
import 'package:arpuro/features/home/domain/air_quality.dart';
import 'package:arpuro/features/home/presentation/home_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const testLocation = HomeLocation(
  latitude: -10.9472,
  longitude: -37.0731,
  isLastKnown: false,
  positionTime: null,
);

HomeAirQuality fakeReading({
  int index = 25,
  bool isStale = false,
  DateTime? observedAt,
  DateTime? updatedAt,
}) => HomeAirQuality(
  index: index,
  band: AirQualityBand.good,
  bandDescription: 'A qualidade do ar está satisfatória.',
  risk: RespiratoryRisk.low,
  riskGuidance: 'Aproveite as atividades ao ar livre.',
  dominantPollutant: 'PM2.5',
  observedAt: observedAt ?? DateTime(2026, 11, 24, 10, 0),
  updatedAt: updatedAt ?? DateTime(2026, 11, 24, 10, 18),
  isStale: isStale,
  locationLabel: 'Localização atual',
  sourceLabel: 'Teste',
  forecast: const [],
  recommendations: const [
    AirQualityRecommendation(
      category: 'activity',
      title: 'Atividades Externas',
      description: 'Liberadas para todos.',
    ),
    AirQualityRecommendation(
      category: 'hydration',
      title: 'Atenção à Hidratação',
      description: 'Beba água ao longo do dia.',
    ),
  ],
);

class FakeAirQualityDataSource implements AirQualityDataSource {
  HomeAirQuality? reading;
  Object? error;
  int calls = 0;

  FakeAirQualityDataSource({this.reading, this.error});

  @override
  Future<HomeAirQuality> fetch(HomeLocation location) async {
    calls++;
    if (error != null) throw error!;
    return reading ?? fakeReading();
  }
}

class FakeAuthService implements AnonymousAuthService {
  int calls = 0;

  @override
  Future<String?> ensureSignedIn() async {
    calls++;
    return 'anon-test-uid';
  }
}

/// Denúncias de exemplo: um foco de fumaça ~800 m ao norte, com 12 relatos,
/// e um descarte em canal ~1,2 km ao sul do [testLocation].
List<PollutionReport> sampleReports() => [
  PollutionReport(
    id: 'fire-1',
    category: ReportCategory.queimada,
    createdAt: DateTime.now().subtract(const Duration(minutes: 12)),
    latitude: testLocation.latitude + 0.0072,
    longitude: testLocation.longitude,
    geohash: '',
    confirmations: 12,
  ),
  PollutionReport(
    id: 'water-1',
    category: ReportCategory.aguaEsgoto,
    createdAt: DateTime.now().subtract(const Duration(minutes: 35)),
    latitude: testLocation.latitude - 0.0108,
    longitude: testLocation.longitude,
    geohash: '',
  ),
];

/// Repositório em memória no lugar do Firestore.
class FakeReportRepository implements ReportRepository {
  final List<PollutionReport> reports;
  final List<NewReportInput> created = [];
  final _changes = StreamController<void>.broadcast();

  FakeReportRepository([List<PollutionReport>? reports])
    : reports = reports ?? sampleReports();

  @override
  Stream<List<PollutionReport>> watchReports() async* {
    yield List.of(reports);
    await for (final _ in _changes.stream) {
      yield List.of(reports);
    }
  }

  @override
  Future<String> create(NewReportInput input) async {
    created.add(input);
    final id = 'new-${created.length}';
    reports.insert(
      0,
      PollutionReport(
        id: id,
        category: input.category,
        createdAt: input.createdAt,
        latitude: input.latitude,
        longitude: input.longitude,
        geohash: '',
      ),
    );
    _changes.add(null);
    return id;
  }

  @override
  Future<void> confirm(String reportId) async => _update(
    reportId,
    (r) => r.copyWithForTest(confirmations: r.confirmations + 1),
  );

  @override
  Future<void> markResolved(String reportId) async => _update(
    reportId,
    (r) => r.copyWithForTest(status: ReportStatus.resolvida),
  );

  void _update(
    String reportId,
    PollutionReport Function(PollutionReport) change,
  ) {
    final index = reports.indexWhere((r) => r.id == reportId);
    reports[index] = change(reports[index]);
    _changes.add(null);
  }
}

extension on PollutionReport {
  PollutionReport copyWithForTest({int? confirmations, ReportStatus? status}) =>
      PollutionReport(
        id: id,
        category: category,
        createdAt: createdAt,
        latitude: latitude,
        longitude: longitude,
        geohash: geohash,
        confirmations: confirmations ?? this.confirmations,
        status: status ?? this.status,
      );
}

/// Envolve [child] num ProviderScope sem rede, GPS nem Firebase.
Widget testApp(
  Widget child, {
  AirQualityDataSource? dataSource,
  AnonymousAuthService? auth,
  ReportRepository? reports,
  bool isOnline = true,
  bool wrapInMaterialApp = true,
}) {
  SharedPreferences.setMockInitialValues({});
  return ProviderScope(
    overrides: [
      anonymousAuthServiceProvider.overrideWithValue(auth ?? FakeAuthService()),
      homeLocationProvider.overrideWith((ref) async => testLocation),
      airQualityDataSourceProvider.overrideWithValue(
        dataSource ?? FakeAirQualityDataSource(),
      ),
      reportRepositoryProvider.overrideWithValue(
        reports ?? FakeReportRepository(),
      ),
      isOnlineProvider.overrideWith((ref) => Stream.value(isOnline)),
    ],
    child: wrapInMaterialApp ? MaterialApp(home: child) : child,
  );
}
