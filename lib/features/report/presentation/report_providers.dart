import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/connectivity_provider.dart';
import '../../../core/utils/geo_distance.dart';
import '../../home/presentation/home_providers.dart';
import '../data/report_media_repository.dart';
import '../data/report_repository.dart';
import '../domain/pollution_report.dart';
import '../domain/report_media_repository.dart';
import '../domain/report_models.dart';
import '../domain/report_repository.dart';

final reportRepositoryProvider = Provider<ReportRepository>(
  (ref) => FirestoreReportRepository(),
);

final reportMediaRepositoryProvider = Provider<ReportMediaRepository>(
  (ref) => FirebaseReportMediaRepository(),
);

final confirmedReportsRepositoryProvider = Provider<ConfirmedReportsRepository>(
  (ref) => const LocalConfirmedReportsRepository(),
);

final pendingPhotoIdsProvider =
    AsyncNotifierProvider<PendingPhotoIdsNotifier, Set<String>>(
      PendingPhotoIdsNotifier.new,
    );

/// Mantém a lista de denúncias com foto aguardando Wi-Fi e sincroniza quando
/// houver conexão Wi-Fi ativa.
class PendingPhotoIdsNotifier extends AsyncNotifier<Set<String>> {
  bool _isSyncing = false;

  @override
  Future<Set<String>> build() async {
    final pending = await ref
        .watch(reportMediaRepositoryProvider)
        .loadPendingUploads();
    return {for (final item in pending) item.reportId};
  }

  Future<void> enqueue(String reportId, Uint8List bytes) async {
    await ref
        .read(reportMediaRepositoryProvider)
        .enqueuePendingPhoto(reportId: reportId, bytes: bytes);
    final current = state.asData?.value ?? <String>{};
    state = AsyncData({...current, reportId});
  }

  Future<void> syncNow() async {
    if (_isSyncing) return;
    _isSyncing = true;
    try {
      final mediaRepo = ref.read(reportMediaRepositoryProvider);
      final reportRepo = ref.read(reportRepositoryProvider);
      await mediaRepo.syncPendingUploads(
        canContinue: () {
          final online = ref.read(isOnlineProvider).asData?.value ?? false;
          final wifi = ref.read(isWifiProvider).asData?.value ?? false;
          return online && wifi;
        },
        onUploaded: (reportId, photoUrl) =>
            reportRepo.attachPhoto(reportId: reportId, photoUrl: photoUrl),
      );
      final remaining = await mediaRepo.loadPendingUploads();
      state = AsyncData({for (final item in remaining) item.reportId});
    } finally {
      _isSyncing = false;
    }
  }
}

/// Observa conectividade Wi-Fi e dispara o envio de fotos pendentes (RNF04).
final reportMediaSyncControllerProvider = Provider<void>((ref) {
  final online = ref.watch(isOnlineProvider).asData?.value ?? false;
  final wifi = ref.watch(isWifiProvider).asData?.value ?? false;
  final pending =
      ref.watch(pendingPhotoIdsProvider).asData?.value ?? const <String>{};

  if (online && wifi && pending.isNotEmpty) {
    unawaited(ref.read(pendingPhotoIdsProvider.notifier).syncNow());
  }
});

final reportsProvider = StreamProvider<List<PollutionReport>>(
  (ref) => ref.watch(reportRepositoryProvider).watchReports(),
);

/// Centro de Aracaju, usado quando a localização do usuário não está pronta.
const _fallbackCenter = (latitude: -10.9472, longitude: -37.0731);

/// Denúncias ativas prontas para o mapa, relativas à posição do usuário.
final mapReportsProvider = Provider<List<MapReport>>((ref) {
  final reports = ref.watch(reportsProvider).asData?.value ?? const [];
  final location = ref.watch(homeLocationProvider).asData?.value;
  final center = location == null
      ? _fallbackCenter
      : (latitude: location.latitude, longitude: location.longitude);
  final now = DateTime.now();

  return [
    for (final report in reports)
      if (!report.isResolved) toMapReport(report, center: center, now: now),
  ];
});

MapReport toMapReport(
  PollutionReport report, {
  required ({double latitude, double longitude}) center,
  required DateTime now,
}) {
  final meters = distanceBetweenMeters(
    center.latitude,
    center.longitude,
    report.latitude,
    report.longitude,
  );
  final position = _projectOnSimulatedMap(report, center);
  return MapReport(
    id: report.id,
    category: report.category,
    title: _titleFor(report.category),
    neighborhood: _coordinatesLabel(report.latitude, report.longitude),
    distanceText: formatDistance(meters),
    timeLabel: formatElapsed(now.difference(report.createdAt)),
    reportCount: report.confirmations,
    normalizedX: position.x,
    normalizedY: position.y,
    hasPlume: report.category == ReportCategory.queimada,
    photoUrl: report.photoUrl,
    exifRemoved: report.exifRemoved,
    isPendingSync: report.isPendingSync,
  );
}

String formatDistance(double meters) {
  if (meters < 1000) return '${(meters / 10).round() * 10} m';
  return '${(meters / 1000).toStringAsFixed(1)} km';
}

String formatElapsed(Duration elapsed) {
  if (elapsed.inMinutes < 1) return 'Agora';
  if (elapsed.inMinutes < 60) return 'Há ${elapsed.inMinutes} min';
  if (elapsed.inHours < 24) return 'Há ${elapsed.inHours} h';
  final days = elapsed.inDays;
  return days == 1 ? 'Há 1 dia' : 'Há $days dias';
}

String _titleFor(ReportCategory category) => switch (category) {
  ReportCategory.queimada => 'Foco de fumaça',
  ReportCategory.aguaEsgoto => 'Descarte irregular de água ou esgoto',
  ReportCategory.lixoEntulho => 'Acúmulo de lixo ou entulho',
  ReportCategory.industria => 'Emissão industrial',
};

String _coordinatesLabel(double lat, double lng) =>
    '${lat.toStringAsFixed(3)}, ${lng.toStringAsFixed(3)}';

/// O mapa ainda é simulado (`MapCanvas`): posiciona o foco em relação ao
/// ponto do usuário, que fica em (0.56, 0.44). ~2,2 km cabem na largura.
/// Será substituído pelas coordenadas reais com o Google Maps.
({double x, double y}) _projectOnSimulatedMap(
  PollutionReport report,
  ({double latitude, double longitude}) center,
) {
  const degreesAcross = 0.02;
  double clamp(double value) => value.clamp(0.08, 0.92);
  return (
    x: clamp(0.56 + (report.longitude - center.longitude) / degreesAcross),
    y: clamp(0.44 - (report.latitude - center.latitude) / degreesAcross),
  );
}

/// Ids das denúncias que este aparelho criou ou já confirmou, para não
/// confirmar duas vezes. Fica só no aparelho, nunca vai para o Firestore.
class ConfirmedReportsNotifier extends AsyncNotifier<Set<String>> {
  ConfirmedReportsRepository get _repository =>
      ref.read(confirmedReportsRepositoryProvider);

  @override
  Future<Set<String>> build() => _repository.loadConfirmedIds();

  Future<void> add(String reportId) async {
    final updated = {...state.asData?.value ?? await future, reportId};
    state = AsyncData(updated);
    await _repository.saveConfirmedIds(updated);
  }
}

final confirmedReportsProvider =
    AsyncNotifierProvider<ConfirmedReportsNotifier, Set<String>>(
      ConfirmedReportsNotifier.new,
    );
