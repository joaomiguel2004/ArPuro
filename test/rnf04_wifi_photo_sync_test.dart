import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:arpuro/features/map/presentation/map_location_providers.dart';
import 'package:arpuro/features/map/presentation/map_providers.dart';
import 'package:arpuro/core/auth/anonymous_auth_service.dart';
import 'package:arpuro/core/network/connectivity_provider.dart';
import 'package:arpuro/core/utils/exif_sanitizer.dart';
import 'package:arpuro/features/camera/domain/captured_photo.dart';
import 'package:arpuro/features/home/presentation/home_providers.dart';
import 'package:arpuro/features/home/presentation/home_screen.dart';
import 'package:arpuro/features/report/data/local_photo_store.dart';
import 'package:arpuro/features/report/data/report_media_repository.dart';
import 'package:arpuro/features/report/presentation/report_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_app.dart';

class _InMemoryPhotoStore implements LocalPhotoStore {
  final Map<String, Uint8List> data = {};

  @override
  Future<void> delete(String reportId) async => data.remove(reportId);

  @override
  Future<List<String>> listIds() async => data.keys.toList();

  @override
  Future<Uint8List?> read(String reportId) async => data[reportId];

  @override
  Future<void> write(String reportId, Uint8List bytes) async =>
      data[reportId] = bytes;
}

class _TestableMediaRepository extends FirebaseReportMediaRepository {
  final List<String> uploads = [];

  _TestableMediaRepository({required super.store});

  @override
  Future<String> uploadPreparedPhoto({
    required String reportId,
    required Uint8List bytes,
  }) async {
    uploads.add(reportId);
    return 'https://example.test/$reportId.jpg';
  }
}

Uint8List _sampleJpegWithExif() {
  List<int> seg(int m, List<int> payload) {
    final len = payload.length + 2;
    return [0xFF, m, (len >> 8) & 0xFF, len & 0xFF, ...payload];
  }

  return Uint8List.fromList([
    0xFF,
    0xD8,
    ...seg(0xE0, ascii.encode('JFIF\x00\x01\x01')),
    ...seg(0xE1, [...ascii.encode('Exif'), 0, 0, ...ascii.encode('GPS_TEST')]),
    ...seg(0xDA, [1, 1, 0, 0, 63, 0]),
    0x42,
    0xFF,
    0xD9,
  ]);
}

void main() {
  test('RNF04: fila interrompe imediatamente ao perder Wi-Fi e retoma no próximo ciclo', () async {
    SharedPreferences.setMockInitialValues({});
    final store = _InMemoryPhotoStore();
    final repo = _TestableMediaRepository(store: store);

    final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]);
    await repo.enqueuePendingPhoto(reportId: 'r1', bytes: bytes);
    await repo.enqueuePendingPhoto(reportId: 'r2', bytes: bytes);

    // Simula perda de Wi-Fi após enviar a primeira foto.
    var wifiChecks = 0;
    final syncedPart1 = await repo.syncPendingUploads(
      canContinue: () => wifiChecks++ == 0,
      onUploaded: (_, _) async {},
    );
    expect(syncedPart1, ['r1']);
    final remainingAfterDrop = await repo.loadPendingUploads();
    expect(remainingAfterDrop.map((e) => e.reportId), ['r2']);
    expect(await store.read('r1'), isNull);
    expect(await store.read('r2'), isNotNull);

    // Wi-Fi volta e finaliza o restante da fila.
    final attachedUrls = <String, String>{};
    final syncedPart2 = await repo.syncPendingUploads(
      canContinue: () => true,
      onUploaded: (id, url) async => attachedUrls[id] = url,
    );
    expect(syncedPart2, ['r2']);
    expect(attachedUrls['r2'], 'https://example.test/r2.jpg');
    expect(await repo.loadPendingUploads(), isEmpty);
    expect(await store.read('r2'), isNull);
  });

  testWidgets(
    'RNF04: em dados móveis guarda foto sem EXIF na fila e envia automaticamente ao conectar no Wi-Fi',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final reports = FakeReportRepository();
      final mediaRepo = FakeReportMediaRepository();
      final riskAlerts = FakeRiskAlertService();
      final rawJpeg = _sampleJpegWithExif();
      mediaRepo.readableFiles['fake/photo.jpg'] = rawJpeg;

      final wifiController = StreamController<bool>.broadcast();
      addTearDown(wifiController.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            anonymousAuthServiceProvider.overrideWithValue(FakeAuthService()),
            homeLocationProvider.overrideWith((ref) async => testLocation),
            airQualityDataSourceProvider.overrideWithValue(
              FakeAirQualityDataSource(),
            ),
            reportRepositoryProvider.overrideWithValue(reports),
            reportMediaRepositoryProvider.overrideWithValue(mediaRepo),
            mapTilesEnabledProvider.overrideWithValue(false),
            windDataSourceProvider.overrideWithValue(FakeWindDataSource()),
            preciseLocationSourceProvider.overrideWithValue(
              FakePreciseLocation(),
            ),
            placeSearchDataSourceProvider.overrideWithValue(FakePlaceSearch()),
            riskAlertServiceProvider.overrideWithValue(riskAlerts),
            isOnlineProvider.overrideWith((ref) => Stream.value(true)),
            isWifiProvider.overrideWith((ref) async* {
              yield false; // Dados móveis inicialmente
              yield* wifiController.stream;
            }),
          ],
          child: MaterialApp(
            home: HomeScreen(
              openCamera: (_) async => CapturedPhoto(
                path: 'fake/photo.jpg',
                readBytes: () async => rawJpeg,
                capturedAt: DateTime.now(),
                latitude: -10.9472,
                longitude: -37.0731,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Abre a câmera e entra em Nova Denúncia sem Wi-Fi.
      await tester.tap(find.byIcon(Icons.camera_alt_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Sem EXIF'), findsOneWidget);
      expect(find.textContaining('Sem Wi-Fi no momento'), findsOneWidget);

      // Envia a denúncia em dados móveis: denúncia completa e foto ficam na fila local.
      await tester.ensureVisible(find.text('Enviar para a Comunidade'));
      await tester.tap(find.text('Enviar para a Comunidade'));
      await tester.pumpAndSettle();

      expect(reports.created, isEmpty);
      expect(mediaRepo.uploadedBytes, isEmpty);
      expect(mediaRepo.pendingBytes.keys, ['new-1']);
      expect(hasMetadataSegments(mediaRepo.pendingBytes['new-1']!), isFalse);

      await tester.tap(find.text('Voltar ao Início'));
      await tester.pumpAndSettle();

      // No mapa, o foco pendente já aparece localmente com aviso de fila Wi-Fi.
      await tester.tap(find.text('Mapa'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.local_fire_department_outlined).first);
      await tester.pumpAndSettle();
      expect(
        find.text('Foto salva no aparelho. Aguardando Wi-Fi para envio.'),
        findsOneWidget,
      );
      expect(
        find.text('Salva no aparelho. Será enviada quando houver Wi-Fi.'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Fechar'));
      await tester.tap(find.text('Fechar'));
      await tester.pumpAndSettle();

      // Conecta ao Wi-Fi: controller dispara sincronização sequencial (texto + foto)!
      wifiController.add(true);
      await tester.pumpAndSettle();

      expect(reports.created, hasLength(1));
      expect(reports.created.single.exifRemoved, isTrue);
      expect(mediaRepo.pendingBytes, isEmpty);
      expect(mediaRepo.uploadedBytes.keys, ['new-1']);
      expect(reports.reports.first.photoUrl, 'fotos_denuncias/new-1');
    },
  );
}
