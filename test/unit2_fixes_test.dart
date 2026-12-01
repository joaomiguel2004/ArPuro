import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:arpuro/core/auth/anonymous_auth_service.dart';
import 'package:arpuro/core/network/connectivity_provider.dart';
import 'package:arpuro/core/utils/exif_sanitizer.dart';
import 'package:arpuro/core/utils/geo_distance.dart';
import 'package:arpuro/features/health/data/health_history_repository.dart';
import 'package:arpuro/features/health/domain/breathing_status.dart';
import 'package:arpuro/features/health/domain/health_guidance.dart';
import 'package:arpuro/features/health/domain/seasonal_forecast.dart';
import 'package:arpuro/features/health/widgets/health_history_chart_card.dart';
import 'package:arpuro/features/home/data/air_quality_cache.dart';
import 'package:arpuro/features/home/data/open_meteo_iqar_calculator.dart';
import 'package:arpuro/features/home/domain/air_quality.dart';
import 'package:arpuro/features/home/domain/home_location.dart';
import 'package:arpuro/features/home/domain/risk_alert_service.dart';
import 'package:arpuro/features/home/presentation/home_screen.dart';
import 'package:arpuro/features/map/widgets/map_filter_chips.dart';
import 'package:arpuro/features/profile/data/regional_export_generator.dart';
import 'package:arpuro/features/profile/domain/regional_export_service.dart';
import 'package:arpuro/features/profile/presentation/profile_screen.dart';
import 'package:arpuro/features/report/domain/pollution_report.dart';
import 'package:arpuro/features/report/domain/report_models.dart';
import 'package:arpuro/features/report/presentation/report_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_app.dart';

class _DelayedAuthService implements AnonymousAuthService {
  String? nextUid;
  int calls = 0;

  @override
  Future<String?> ensureSignedIn() async {
    calls++;
    return nextUid;
  }
}

Uint8List _webpChunk(String fourCc, List<int> payload) {
  final len = payload.length;
  final out = <int>[
    ...ascii.encode(fourCc),
    len & 0xFF,
    (len >> 8) & 0xFF,
    (len >> 16) & 0xFF,
    (len >> 24) & 0xFF,
    ...payload,
  ];
  if (len.isOdd) out.add(0);
  return Uint8List.fromList(out);
}

Uint8List _buildSampleWebpWithExif() {
  final vp8x = List<int>.filled(10, 0);
  vp8x[0] = 0x2C; // ICCP (0x20) + EXIF (0x08) + XMP (0x04)
  final body = <int>[
    ...ascii.encode('WEBP'),
    ..._webpChunk('VP8X', vp8x),
    ..._webpChunk('VP8 ', [0x01, 0x02, 0x03, 0x04]),
    ..._webpChunk('EXIF', ascii.encode('GPS_SECRET_DATA')),
    ..._webpChunk('XMP ', ascii.encode('<xmp>CAMERA_TEST</xmp>')),
    ..._webpChunk('ICCP', [0xAA, 0xBB]),
  ];
  final riffSize = body.length;
  return Uint8List.fromList([
    ...ascii.encode('RIFF'),
    riffSize & 0xFF,
    (riffSize >> 8) & 0xFF,
    (riffSize >> 16) & 0xFF,
    (riffSize >> 24) & 0xFF,
    ...body,
  ]);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Clean Architecture: camada domain não importa UI, Firebase nem IO de dados', () {
    final domainDir = Directory('lib/features');
    final forbiddenPatterns = [
      'package:flutter/',
      'package:cloud_firestore/',
      'package:firebase_',
      'package:shared_preferences/',
      'package:camera/',
      'package:http/',
      'package:geolocator/',
      'package:connectivity_plus/',
      'package:flutter_map/',
      'package:workmanager/',
    ];

    final violations = <String>[];
    for (final entity in domainDir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final normalizedPath = entity.path.replaceAll('\\', '/');
      if (!normalizedPath.contains('/domain/')) continue;
      final content = entity.readAsStringSync();
      for (final forbidden in forbiddenPatterns) {
        if (content.contains(forbidden)) {
          violations.add('$normalizedPath importa $forbidden');
        }
      }
    }
    expect(violations, isEmpty);
  });

  test('RNF02: stripImageMetadata limpa EXIF/XMP/ICCP de WebP e atualiza flags VP8X', () {
    final raw = _buildSampleWebpWithExif();
    expect(detectImageMimeType(raw), 'image/webp');
    expect(hasMetadataSegments(raw), isTrue);

    final sanitized = stripImageMetadata(raw);
    expect(detectImageMimeType(sanitized), 'image/webp');
    expect(hasMetadataSegments(sanitized), isFalse);
    expect(utf8.decode(sanitized, allowMalformed: true), isNot(contains('GPS_SECRET_DATA')));
    // Bitmask VP8X (offset 20) teve flags de metadados (0x2C) zeradas.
    expect(sanitized[20] & 0x2C, 0);
  });

  test('App aberto offline enfileira denúncia sem perder e envia antes da foto ao conectar', () async {
    final reports = FakeReportRepository();
    final media = FakeReportMediaRepository();
    final auth = _DelayedAuthService()..nextUid = null;
    final onlineCtrl = StreamController<bool>.broadcast();
    final wifiCtrl = StreamController<bool>.broadcast();
    addTearDown(() async {
      await onlineCtrl.close();
      await wifiCtrl.close();
    });

    final rawJpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xC0, 0x00, 0x04, 0x01, 0x02, 0xFF, 0xD9]);
    final container = ProviderContainer(
      overrides: [
        anonymousAuthServiceProvider.overrideWithValue(auth),
        reportRepositoryProvider.overrideWithValue(reports),
        reportMediaRepositoryProvider.overrideWithValue(media),
        isOnlineProvider.overrideWith((_) async* {
          yield false;
          yield* onlineCtrl.stream;
        }),
        isWifiProvider.overrideWith((_) async* {
          yield false;
          yield* wifiCtrl.stream;
        }),
      ],
    );
    addTearDown(container.dispose);

    container.listen(reportMediaSyncControllerProvider, (_, _) {});
    await pumpEventQueue();

    final draftId = reports.allocateId();
    await container.read(pendingReportsProvider.notifier).enqueue(
      QueuedReportDraft(
        id: draftId,
        category: ReportCategory.outros,
        createdAt: DateTime.now(),
        latitude: -10.95,
        longitude: -37.07,
        hasPhoto: true,
        exifRemoved: true,
      ),
    );
    await container.read(pendingPhotoIdsProvider.notifier).enqueue(draftId, rawJpeg);
    expect(reports.created, isEmpty);
    expect(media.uploadedBytes, isEmpty);

    // Conexão e autenticação voltam no Wi-Fi: denúncia sobe antes da foto.
    auth.nextUid = 'anon-reconnected';
    onlineCtrl.add(true);
    wifiCtrl.add(true);
    await pumpEventQueue(times: 30);

    expect(reports.created, hasLength(1));
    expect(reports.created.single.category, ReportCategory.outros);
    expect(media.uploadedBytes.keys, [draftId]);
    expect(reports.reports.first.photoUrl, 'fotos_denuncias/$draftId');
    expect(await container.read(pendingReportsProvider.future), isEmpty);
  });

  test('Expiração em 30 dias, limite de spam (>=3), RF08 (5 km) e cache regional/antigo', () async {
    final now = DateTime(2026, 12, 1, 12, 0);
    final fresh = PollutionReport(
      id: 'ok',
      category: ReportCategory.outros,
      createdAt: now.subtract(const Duration(days: 5)),
      latitude: -10.95,
      longitude: -37.07,
      geohash: '',
    );
    final expired = PollutionReport(
      id: 'old',
      category: ReportCategory.queimada,
      createdAt: now.subtract(const Duration(days: 31)),
      latitude: -10.95,
      longitude: -37.07,
      geohash: '',
    );
    final spammed = PollutionReport(
      id: 'spam',
      category: ReportCategory.queimada,
      createdAt: now.subtract(const Duration(hours: 2)),
      latitude: -10.95,
      longitude: -37.07,
      geohash: '',
      spamFlags: 3,
    );

    expect(fresh.isVisibleOnMap(now), isTrue);
    expect(expired.isVisibleOnMap(now), isFalse);
    expect(spammed.isVisibleOnMap(now), isFalse);
    expect(
      isWithinCommunityValidationRadius(
        userLatitude: -10.95,
        userLongitude: -37.07,
        targetLatitude: -10.955,
        targetLongitude: -37.07,
      ),
      isTrue,
    );
    expect(
      isWithinCommunityValidationRadius(
        userLatitude: -10.95,
        userLongitude: -37.07,
        targetLatitude: -11.05,
        targetLongitude: -37.07,
      ),
      isFalse,
    );

    // Cache regional (>30 km) e cache antigo (>2 dias) têm rótulos honestos.
    const cache = AirQualityCache();
    await cache.save(
      fakeReading(index: 55),
      location: testLocation,
      savedAt: now.subtract(const Duration(days: 3)),
    );
    final oldSameRegion = await cache.load(currentLocation: testLocation, now: now);
    expect(oldSameRegion?.locationLabel, 'Último índice salvo (há 3 dias)');

    final movedCity = await cache.load(
      currentLocation: const HomeLocation(
        latitude: -12.97,
        longitude: -38.50,
        isLastKnown: false,
        positionTime: null,
      ),
      now: now,
    );
    expect(movedCity?.locationLabel, 'Último índice salvo (outra região)');
  });

  test('Saúde: alerta considera previsão +6h, IQAr tolera pequenas falhas e sazonal ignora outro ano', () {
    final now = DateTime(2026, 12, 1, 10, 0);
    final worsening = HomeAirQuality(
      index: 22,
      band: AirQualityBand.good,
      bandDescription: 'Boa',
      risk: RespiratoryRisk.low,
      riskGuidance: 'Bom',
      dominantPollutant: 'MP2,5',
      observedAt: now,
      isStale: false,
      locationLabel: 'Localização atual',
      sourceLabel: 'Open-Meteo',
      forecast: [
        AirQualityForecastPoint(
          time: now.add(const Duration(hours: 3)),
          index: 55,
          band: AirQualityBand.moderate,
        ),
      ],
      recommendations: const [],
    );
    final banner = buildFriendlyHealthBanner(worsening);
    expect(banner.title, 'Ar Limpo Agora');
    expect(banner.description, contains('próximas 6 horas'));

    // 2 horas faltantes em 24h (>2/3 válido) ainda calcula IQAr normalmente.
    final nowUtc = DateTime.now().toUtc();
    final cur = DateTime.utc(nowUtc.year, nowUtc.month, nowUtc.day, nowUtc.hour);
    final times = <int>[];
    final pm25 = <double?>[];
    final empty = <double?>[];
    for (var offset = -30; offset <= 4; offset++) {
      times.add(cur.add(Duration(hours: offset)).millisecondsSinceEpoch ~/ 1000);
      pm25.add(offset == -5 || offset == -4 ? null : 15.0);
      empty.add(null);
    }
    final iqarResult = calculateOpenMeteoIqar({
      'utc_offset_seconds': 0,
      'hourly': {
        'time': times,
        'pm10': empty,
        'pm2_5': pm25,
        'carbon_monoxide': empty,
        'nitrogen_dioxide': empty,
        'sulphur_dioxide': empty,
        'ozone': empty,
      },
    });
    expect(iqarResult['index'], inInclusiveRange(0, 40));

    // Sazonal ignora denúncia de 2 anos atrás.
    final seasonal = SeasonalForecast(
      locationLabel: 'Localização atual',
      months: const [
        SeasonalMonthPoint(
          month: 12,
          referenceYear: 2025,
          averageIqar: 28,
          peakIqar: 42,
          band: AirQualityBand.moderate,
          dominantPollutant: 'MP2,5',
          relativeFill: 0.7,
        ),
      ],
      updatedAt: now.toUtc(),
      sourceLabel: 'Open-Meteo',
    );
    final enriched = seasonal.withCommunityReports(
      [
        PollutionReport(
          id: 'very-old',
          category: ReportCategory.queimada,
          createdAt: now.subtract(const Duration(days: 730)),
          latitude: testLocation.latitude,
          longitude: testLocation.longitude,
          geohash: '',
        ),
        PollutionReport(
          id: 'recent',
          category: ReportCategory.queimada,
          createdAt: now.subtract(const Duration(hours: 2)),
          latitude: testLocation.latitude,
          longitude: testLocation.longitude,
          geohash: '',
        ),
      ],
      centerLatitude: testLocation.latitude,
      centerLongitude: testLocation.longitude,
      now: now,
    );
    expect(enriched.totalCommunityReports, 1);
    expect(enriched.totalFireReports, 1);
    expect(
      shouldTriggerRiskAlertForSettings(
        fakeReading(index: 65, band: AirQualityBand.poor, risk: RespiratoryRisk.high),
        sensitiveGroupsEnabled: true,
      ),
      isTrue,
    );
  });

  test('Histórico diário e Exportação PDF/CSV real sem dados pessoais', () async {
    const historyRepo = LocalHealthHistoryRepository();
    final day = DateTime(2026, 12, 1, 10, 0);
    await historyRepo.recordAirQuality(
      date: day,
      iqar: 35,
      dominantPollutant: 'MP2,5',
      locationLabel: 'Centro',
    );
    final entries = await historyRepo.recordSymptom(
      date: day,
      status: BreathingStatus.cough,
    );
    expect(entries, hasLength(1));
    expect(entries.single.maxIqar, 35);
    expect(entries.single.breathingStatus, BreathingStatus.cough);

    final exporter = RegionalExportGenerator(saver: FakeExportFileSaver());
    final csv = await exporter.generate(
      format: ExportFormat.csv,
      airQuality: fakeReading(index: 35),
      reports: sampleReports(),
      healthHistory: entries,
      now: day,
    );
    expect(csv.bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
    expect(csv.textPreview, contains('RNF02_SEM_DADOS_PESSOAIS'));
    expect(csv.textPreview, contains('HISTORICO_SAUDE'));

    final pdf = await exporter.generate(
      format: ExportFormat.pdf,
      airQuality: fakeReading(index: 35),
      reports: sampleReports(),
      healthHistory: entries,
      now: day,
    );
    final pdfText = latin1.decode(pdf.bytes);
    expect(pdfText.startsWith('%PDF-1.4'), isTrue);
    expect(pdfText, contains('xref'));
    expect(pdfText.trimRight().endsWith('%%EOF'), isTrue);
  });

  testWidgets(
    'RF11 filtros temporais, RF08 aviso >5 km, spam, Favoritos (Mapa/Home/Perfil) e Histórico Gráfico',
    (WidgetTester tester) async {
      final oldReport = PollutionReport(
        id: 'old-week',
        category: ReportCategory.outros,
        createdAt: DateTime.now().subtract(const Duration(days: 10)),
        latitude: testLocation.latitude + 0.004,
        longitude: testLocation.longitude,
        geohash: '',
      );
      final farReport = PollutionReport(
        id: 'far-away',
        category: ReportCategory.queimada,
        createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
        latitude: testLocation.latitude + 0.055, // ~6.1 km (> 5 km)
        longitude: testLocation.longitude,
        geohash: '',
      );
      final repository = FakeReportRepository([
        farReport,
        oldReport,
      ]);

      await tester.pumpWidget(testApp(const HomeScreen(), reports: repository));
      await tester.pumpAndSettle();

      // Vai para o Mapa e valida filtro temporal RF11 + Outros + sinalização de spam.
      await tester.tap(find.text('Mapa'));
      await tester.pumpAndSettle();
      final categoryScroller = find.descendant(
        of: find.byType(MapFilterChips),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(
        find.text('⚠️ Outros'),
        150,
        scrollable: categoryScroller,
      );
      await tester.pumpAndSettle();
      expect(find.text('⚠️ Outros'), findsOneWidget);
      expect(find.text('Últimas 24h'), findsOneWidget);

      await tester.tap(find.text('⚠️ Outros'));
      await tester.pumpAndSettle();
      expect(find.text('1 ocorrência(s) ativa(s) na região.'), findsOneWidget);

      // Sinaliza o foco próximo como falso / spam e verifica remoção ao atingir 3.
      await tester.tap(find.byIcon(Icons.report_problem_outlined).first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Sinalizar foco falso / spam'));
      await tester.tap(find.text('Sinalizar foco falso / spam'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sinalizar'));
      await tester.pumpAndSettle();
      expect(repository.spamFlags.single.reportId, 'old-week');
      await tester.tap(find.text('Fechar'));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      repository.flagSpamByOthers('old-week', times: 2);
      await tester.pumpAndSettle();
      expect(find.text('Nenhuma ocorrência encontrada para este filtro.'), findsOneWidget);

      // Recarrega filtros e valida Últimas 24h + bloqueio RF08 (> 5 km) no foco distante.
      await tester.tap(find.text('⚠️ Outros')); // desmarca Outros -> Todos
      await tester.pumpAndSettle();
      await tester.tap(find.text('Últimas 24h'));
      await tester.pumpAndSettle();
      expect(find.textContaining('6.1 km'), findsWidgets);
      await tester.tap(find.text('Atenção na Região'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Aproxime-se a até 5 km'), findsOneWidget);
      await tester.tap(find.text('Fechar'));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      // Busca "Jardins" no Mapa e salva como Favorito.
      await tester.tap(find.text('Todos os períodos'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Jardins');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.bookmark_border).first);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.bookmark), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      // Volta para a Home: barra de favoritos aparece e troca para Jardins.
      await tester.tap(find.text('Início'));
      await tester.pumpAndSettle();
      expect(find.text('GPS atual'), findsOneWidget);
      await tester.tap(find.text('Jardins').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Jardins ·'), findsOneWidget);

      // Aba Saúde exibe gráfico nativo de Histórico Diário e Sintomas.
      await tester.tap(find.text('Saúde'));
      await tester.pumpAndSettle();
      expect(find.byType(HealthHistoryChartCard), findsOneWidget);
      expect(find.text('Histórico Diário e Sintomas'), findsOneWidget);

      // Volta à Home -> Perfil: valida Anonimato Sempre Ativo, Favoritos e Exportação PDF/CSV pelo painel.
      await tester.tap(find.text('Início'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('U'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.text('Anonimato Sempre Ativo'), findsOneWidget);
      expect(find.text('LOCAIS FAVORITOS'), findsOneWidget);
      expect(find.text('Jardins'), findsWidgets);
      // A exportação fica dentro do Painel para gestores.
      await tester.ensureVisible(find.text('Painel para gestores'));
      await tester.tap(find.text('Painel para gestores'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Exportar Dados Regionais (.PDF / .CSV)'));
      await tester.tap(find.text('Exportar Dados Regionais (.PDF / .CSV)'));
      await tester.pumpAndSettle();
      expect(find.text('Relatório em .PDF'), findsOneWidget);
      await tester.tap(find.text('Relatório em .PDF'));
      await tester.pumpAndSettle();
      expect(find.text('Relatório PDF Gerado'), findsOneWidget);
    },
  );
}
