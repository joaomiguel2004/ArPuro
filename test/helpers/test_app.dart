import 'dart:async';
import 'dart:typed_data';

import 'package:arpuro/core/auth/anonymous_auth_service.dart';
import 'package:arpuro/core/network/connectivity_provider.dart';
import 'package:arpuro/core/utils/exif_sanitizer.dart';
import 'package:arpuro/features/health/domain/seasonal_forecast.dart';
import 'package:arpuro/features/health/domain/seasonal_forecast_repository.dart';
import 'package:arpuro/features/health/presentation/health_providers.dart';
import 'package:arpuro/features/report/domain/pollution_report.dart';
import 'package:arpuro/features/report/domain/report_media.dart';
import 'package:arpuro/features/report/domain/report_media_repository.dart';
import 'package:arpuro/features/report/domain/report_models.dart';
import 'package:arpuro/features/report/domain/report_repository.dart';
import 'package:arpuro/features/report/presentation/report_providers.dart';
import 'package:arpuro/features/home/data/air_quality_repository.dart';
import 'package:arpuro/features/home/domain/air_quality.dart';
import 'package:arpuro/features/home/domain/home_location.dart';
import 'package:arpuro/features/home/domain/risk_alert_service.dart';
import 'package:arpuro/features/home/presentation/home_providers.dart';
import 'package:arpuro/features/map/domain/map_place.dart';
import 'package:arpuro/features/map/domain/wind.dart';
import 'package:arpuro/features/map/presentation/map_location_providers.dart';
import 'package:arpuro/features/map/presentation/map_providers.dart';
import 'package:arpuro/features/map/widgets/map_filter_chips.dart';
import 'package:arpuro/features/profile/data/export_file_saver.dart';
import 'package:arpuro/features/profile/presentation/export_providers.dart';
import 'package:arpuro/features/water/domain/water_attention.dart';
import 'package:arpuro/features/water/presentation/water_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const testLocation = HomeLocation(
  latitude: -10.9472,
  longitude: -37.0731,
  isLastKnown: false,
  positionTime: null,
);

HomeAirQuality fakeReading({
  int index = 25,
  AirQualityBand band = AirQualityBand.good,
  RespiratoryRisk risk = RespiratoryRisk.low,
  String? riskGuidance,
  bool isStale = false,
  DateTime? observedAt,
  DateTime? updatedAt,
}) => HomeAirQuality(
  index: index,
  band: band,
  bandDescription: 'A qualidade do ar está satisfatória.',
  risk: risk,
  riskGuidance: riskGuidance ?? 'Aproveite as atividades ao ar livre.',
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
  int _nextId = 0;

  FakeReportRepository([List<PollutionReport>? reports])
    : reports = reports ?? sampleReports();

  @override
  String allocateId() => 'new-${++_nextId}';

  @override
  Stream<List<PollutionReport>> watchReports() async* {
    yield List.of(reports);
    await for (final _ in _changes.stream) {
      yield List.of(reports);
    }
  }

  @override
  Stream<List<PollutionReport>> watchReportsByIds(Set<String> ids) =>
      watchReports().map(
        (all) => [
          for (final report in all)
            if (ids.contains(report.id)) report,
        ],
      );

  /// Simula outra pessoa tocando em "Eu também vi isso".
  void confirmByOthers(String reportId, {int times = 1}) => _update(
    reportId,
    (r) => r.copyWithForTest(confirmations: r.confirmations + times),
  );

  @override
  Future<String> create(
    NewReportInput input, {
    String? reportId,
    bool awaitServerCommit = false,
  }) async {
    created.add(input);
    final id = reportId ?? 'new-${++_nextId}';
    reports.removeWhere((r) => r.id == id);
    reports.insert(
      0,
      PollutionReport(
        id: id,
        category: input.category,
        createdAt: input.createdAt,
        latitude: input.latitude,
        longitude: input.longitude,
        geohash: '',
        photoUrl: input.photoUrl,
        exifRemoved: input.exifRemoved,
      ),
    );
    _changes.add(null);
    return id;
  }

  @override
  Future<void> attachPhoto({
    required String reportId,
    required String photoUrl,
    bool awaitServerCommit = false,
  }) async => _update(
    reportId,
    (r) => r.copyWithForTest(photoUrl: photoUrl, exifRemoved: true),
  );

  final List<({String reportId, String sessionUid})> confirmationsLog = [];

  @override
  Future<void> confirm(String reportId, {required String sessionUid}) async {
    confirmationsLog.add((reportId: reportId, sessionUid: sessionUid));
    _update(
      reportId,
      (r) => r.copyWithForTest(confirmations: r.confirmations + 1),
    );
  }

  final List<({String reportId, String sessionUid})> photoFlags = [];

  @override
  Future<void> flagPhoto(String reportId, {required String sessionUid}) async {
    photoFlags.add((reportId: reportId, sessionUid: sessionUid));
    _update(reportId, (r) => r.copyWithForTest(photoFlags: r.photoFlags + 1));
  }

  /// Simula outras pessoas denunciando a foto.
  void flagPhotoByOthers(String reportId, {int times = 1}) => _update(
    reportId,
    (r) => r.copyWithForTest(photoFlags: r.photoFlags + times),
  );

  final List<({String reportId, String sessionUid})> resolutionVotes = [];

  @override
  Future<void> voteResolved(
    String reportId, {
    required String sessionUid,
  }) async {
    resolutionVotes.add((reportId: reportId, sessionUid: sessionUid));
    _update(
      reportId,
      (r) => r.copyWithForTest(resolutionVotes: r.resolutionVotes + 1),
    );
  }

  /// Simula outras pessoas tocando em "Foi resolvido".
  void voteResolvedByOthers(String reportId, {int times = 1}) => _update(
    reportId,
    (r) => r.copyWithForTest(resolutionVotes: r.resolutionVotes + times),
  );

  final List<({String reportId, String sessionUid})> spamFlags = [];

  @override
  Future<void> flagSpam(String reportId, {required String sessionUid}) async {
    spamFlags.add((reportId: reportId, sessionUid: sessionUid));
    _update(reportId, (r) => r.copyWithForTest(spamFlags: r.spamFlags + 1));
  }

  /// Simula outras pessoas sinalizando o foco como falso/spam.
  void flagSpamByOthers(String reportId, {int times = 1}) => _update(
    reportId,
    (r) => r.copyWithForTest(spamFlags: r.spamFlags + times),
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
  PollutionReport copyWithForTest({
    int? confirmations,
    ReportStatus? status,
    String? photoUrl,
    bool? exifRemoved,
    int? photoFlags,
    int? resolutionVotes,
    int? spamFlags,
  }) => PollutionReport(
    id: id,
    category: category,
    createdAt: createdAt,
    latitude: latitude,
    longitude: longitude,
    geohash: geohash,
    photoUrl: photoUrl ?? this.photoUrl,
    exifRemoved: exifRemoved ?? this.exifRemoved,
    confirmations: confirmations ?? this.confirmations,
    status: status ?? this.status,
    resolutionVotes: resolutionVotes ?? this.resolutionVotes,
    photoFlags: photoFlags ?? this.photoFlags,
    photoModeration: photoModeration,
    spamFlags: spamFlags ?? this.spamFlags,
  );
}

class FakeRiskAlertService implements RiskAlertService {
  final List<HomeAirQuality> alerts = [];
  int permissionRequests = 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return true;
  }

  @override
  Future<void> notifyIfRiskAtLeast(
    HomeAirQuality reading, {
    RespiratoryRisk minRisk = RespiratoryRisk.critical,
  }) async {
    if (shouldTriggerRiskAlert(reading, minRisk: minRisk)) {
      alerts.add(reading);
    }
  }
}

class FakeReportMediaRepository implements ReportMediaRepository {
  final Map<String, Uint8List> pendingBytes = {};
  final Map<String, Uint8List> uploadedBytes = {};
  final Map<String, Uint8List> readableFiles = {};

  @override
  Future<Uint8List?> readCapturedBytes(
    String path,
    Future<Uint8List> Function() read,
  ) async {
    if (readableFiles.containsKey(path)) return readableFiles[path];
    if (path.isNotEmpty) return null;
    try {
      return await read();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<PreparedReportMedia> preparePhoto(Uint8List rawBytes) async {
    final sanitized = stripImageMetadata(rawBytes);
    return PreparedReportMedia(
      bytes: sanitized,
      exifRemoved: !hasMetadataSegments(sanitized),
    );
  }

  @override
  Future<String> uploadPreparedPhoto({
    required String reportId,
    required Uint8List bytes,
  }) async {
    uploadedBytes[reportId] = bytes;
    return 'fotos_denuncias/$reportId';
  }

  @override
  Future<Uint8List?> loadPhoto(String photoRef) async =>
      uploadedBytes[photoRef.split('/').last];

  @override
  Future<void> enqueuePendingPhoto({
    required String reportId,
    required Uint8List bytes,
  }) async {
    pendingBytes[reportId] = bytes;
  }

  @override
  Future<List<PendingPhotoUpload>> loadPendingUploads() async => [
    for (final id in pendingBytes.keys)
      PendingPhotoUpload(reportId: id, queuedAt: DateTime(2026, 11, 29)),
  ];

  @override
  Future<List<String>> syncPendingUploads({
    required bool Function() canContinue,
    required Future<void> Function(String reportId, String photoUrl) onUploaded,
  }) async {
    final ids = List<String>.from(pendingBytes.keys);
    final uploaded = <String>[];
    for (final id in ids) {
      if (!canContinue()) break;
      final bytes = pendingBytes.remove(id);
      if (bytes == null) continue;
      final url = await uploadPreparedPhoto(reportId: id, bytes: bytes);
      await onUploaded(id, url);
      uploaded.add(id);
    }
    return uploaded;
  }
}

class FakeSeasonalForecastDataSource implements SeasonalForecastDataSource {
  @override
  Future<SeasonalForecast> fetch(
    HomeLocation location, {
    required DateTime now,
  }) async {
    final months = [
      for (var offset = 0; offset < 4; offset++)
        SeasonalMonthPoint(
          month: DateTime(now.year - 1, now.month + offset, 1).month,
          referenceYear: DateTime(now.year - 1, now.month + offset, 1).year,
          averageIqar: offset == 2 ? 62 : 28 + offset * 6,
          peakIqar: offset == 2 ? 96 : 36 + offset * 12,
          band: offset == 2
              ? AirQualityBand.poor
              : (offset == 1 ? AirQualityBand.moderate : AirQualityBand.good),
          dominantPollutant: offset == 2 ? 'MP2,5' : 'Ozônio',
          relativeFill: offset == 2 ? 1.0 : 0.38 + offset * 0.14,
        ),
    ];
    return SeasonalForecast(
      locationLabel: location.label,
      months: months,
      updatedAt: now.toUtc(),
      sourceLabel: 'Open-Meteo CAMS (teste) + Firestore',
    );
  }
}

/// Envolve [child] num ProviderScope sem rede, GPS nem Firebase.
Widget testApp(
  Widget child, {
  AirQualityDataSource? dataSource,
  SeasonalForecastDataSource? seasonalDataSource,
  AnonymousAuthService? auth,
  ReportRepository? reports,
  RiskAlertService? riskAlerts,
  ReportMediaRepository? reportMedia,
  PreciseLocationSource? preciseLocation,
  PlaceSearchDataSource? placeSearch,
  bool isOnline = true,
  bool isWifi = true,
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
      seasonalForecastDataSourceProvider.overrideWithValue(
        seasonalDataSource ?? FakeSeasonalForecastDataSource(),
      ),
      reportRepositoryProvider.overrideWithValue(
        reports ?? FakeReportRepository(),
      ),
      riskAlertServiceProvider.overrideWithValue(
        riskAlerts ?? FakeRiskAlertService(),
      ),
      reportMediaRepositoryProvider.overrideWithValue(
        reportMedia ?? FakeReportMediaRepository(),
      ),
      isOnlineProvider.overrideWith((ref) => Stream.value(isOnline)),
      isWifiProvider.overrideWith((ref) => Stream.value(isOnline && isWifi)),
      // Sem download de tiles do OpenStreetMap nos testes.
      mapTilesEnabledProvider.overrideWithValue(false),
      windDataSourceProvider.overrideWithValue(FakeWindDataSource()),
      waterWeatherDataSourceProvider.overrideWithValue(
        FakeWaterWeatherDataSource(),
      ),
      preciseLocationSourceProvider.overrideWithValue(
        preciseLocation ?? FakePreciseLocation(),
      ),
      placeSearchDataSourceProvider.overrideWithValue(
        placeSearch ?? FakePlaceSearch(),
      ),
      exportFileSaverProvider.overrideWithValue(FakeExportFileSaver()),
    ],
    child: wrapInMaterialApp ? MaterialApp(home: child) : child,
  );
}

class FakeExportFileSaver implements ExportFileSaver {
  final Map<String, Uint8List> saved = {};

  @override
  Future<String?> saveFile({
    required String filename,
    required Uint8List bytes,
  }) async {
    saved[filename] = bytes;
    return '/memory/$filename';
  }
}

/// Vento fixo: 12 km/h vindo de nordeste.
class FakeWindDataSource implements WindDataSource {
  @override
  Future<WindReading> fetchCurrent({
    required double latitude,
    required double longitude,
  }) async => WindReading(
    speedKmh: 12,
    fromDegrees: 45,
    observedAt: DateTime(2026, 11, 30, 12),
  );
}

/// GPS de alta precisão do mapa. Por padrão não responde, e o mapa usa a
/// posição da Home ([testLocation]).
class FakePreciseLocation implements PreciseLocationSource {
  UserPosition? position;

  FakePreciseLocation([this.position]);

  @override
  Future<UserPosition?> current() async => position;
}

/// Busca de lugares sem rede: conhece só o bairro Jardins, ~800 m ao norte
/// do [testLocation] (onde está a queimada de exemplo).
class FakePlaceSearch implements PlaceSearchDataSource {
  final List<String> queries = [];

  @override
  Future<List<MapPlace>> search(
    String query, {
    required double nearLatitude,
    required double nearLongitude,
  }) async {
    queries.add(query);
    if (!query.toLowerCase().contains('jardins')) return const [];
    return [
      MapPlace(
        name: 'Jardins',
        subtitle: 'Aracaju, Sergipe',
        latitude: testLocation.latitude + 0.0072,
        longitude: testLocation.longitude,
      ),
    ];
  }
}

/// Clima sem chuva nem calor: o card da água depende só das denúncias.
class FakeWaterWeatherDataSource implements WaterWeatherDataSource {
  WaterWeather weather;
  Object? error;

  FakeWaterWeatherDataSource({
    this.weather = const WaterWeather(rainLast24hMm: 0, hotDaysInRow: 0),
    this.error,
  });

  @override
  Future<WaterWeather> fetch({
    required double latitude,
    required double longitude,
    required DateTime now,
  }) async {
    if (error != null) throw error!;
    return weather;
  }
}

/// Abre o painel de filtros do mapa, toca nas opções na ordem dada e fecha
/// em "Pronto".
Future<void> applyMapFilters(WidgetTester tester, List<String> options) async {
  await tester.tap(find.byTooltip('Filtrar focos'));
  await tester.pumpAndSettle();
  for (final option in options) {
    await tester.tap(
      find.descendant(
        of: find.byType(MapFilterSheet),
        matching: find.text(option),
      ),
    );
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text('Pronto'));
  await tester.pumpAndSettle();
}
