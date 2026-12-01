import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/anonymous_auth_service.dart';
import '../../../core/background/background_sync_worker.dart';
import '../../../core/network/connectivity_provider.dart';
import '../../../core/utils/geo_distance.dart';
import '../../home/presentation/home_providers.dart';
import '../../map/presentation/map_location_providers.dart';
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

final reportActionsRepositoryProvider = Provider<ReportActionsRepository>(
  (ref) => const LocalReportActionsRepository(),
);

final pendingReportsRepositoryProvider = Provider<PendingReportsRepository>(
  (ref) => LocalPendingReportsRepository(),
);

final reportsCacheRepositoryProvider = Provider<ReportsCacheRepository>(
  (ref) => const LocalReportsCacheRepository(),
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
    // Agendamento em segundo plano: a fila local já está gravada, então a
    // confirmação da denúncia não espera o canal do WorkManager responder.
    unawaited(BackgroundSyncWorker.scheduleImmediateWifiSync());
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
        onUploaded: (reportId, photoUrl) => reportRepo.attachPhoto(
          reportId: reportId,
          photoUrl: photoUrl,
          awaitServerCommit: true,
        ),
      );
      final remaining = await mediaRepo.loadPendingUploads();
      state = AsyncData({for (final item in remaining) item.reportId});
    } finally {
      _isSyncing = false;
    }
  }
}

/// Fila de denúncias completas (texto + coordenadas + foto associada)
/// aguardando Wi-Fi e sessão anônima no Firebase para subir sem corrida (RNF04).
class PendingReportsNotifier extends AsyncNotifier<List<QueuedReportDraft>> {
  bool _isSyncing = false;

  @override
  Future<List<QueuedReportDraft>> build() =>
      ref.watch(pendingReportsRepositoryProvider).loadPending();

  Future<void> enqueue(QueuedReportDraft draft) async {
    await ref.read(pendingReportsRepositoryProvider).enqueue(draft);
    final current = state.asData?.value ?? await future;
    state = AsyncData([
      for (final item in current)
        if (item.id != draft.id) item,
      draft,
    ]);
    // Agendamento em segundo plano: a fila local já está gravada, então a
    // confirmação da denúncia não espera o canal do WorkManager responder.
    unawaited(BackgroundSyncWorker.scheduleImmediateWifiSync());
  }

  Future<void> syncNow() async {
    if (_isSyncing) return;
    _isSyncing = true;
    try {
      final pendingRepo = ref.read(pendingReportsRepositoryProvider);
      final drafts = await pendingRepo.loadPending();
      if (drafts.isEmpty) return;

      final online = ref.read(isOnlineProvider).asData?.value ?? false;
      final wifi = ref.read(isWifiProvider).asData?.value ?? false;
      if (!online || !wifi) return;

      // Garante autenticação anônima antes de enviar qualquer item offline,
      // evitando PERMISSION_DENIED caso o app tenha sido aberto sem internet.
      final uid = await ref.read(anonymousAuthServiceProvider).ensureSignedIn();
      if (uid == null) return;

      final reportRepo = ref.read(reportRepositoryProvider);
      for (final draft in drafts) {
        final stillOnline = ref.read(isOnlineProvider).asData?.value ?? false;
        final stillWifi = ref.read(isWifiProvider).asData?.value ?? false;
        if (!stillOnline || !stillWifi) break;

        try {
          await reportRepo.create(
            draft.toNewReportInput(),
            reportId: draft.id,
            awaitServerCommit: true,
          );
          await pendingRepo.remove(draft.id);
        } catch (_) {
          // Mantém o rascunho na fila local para a próxima janela de Wi-Fi.
        }
      }

      state = AsyncData(await pendingRepo.loadPending());
      // Só depois que as denúncias pais existem no servidor dispara as fotos.
      await ref.read(pendingPhotoIdsProvider.notifier).syncNow();
    } finally {
      _isSyncing = false;
    }
  }
}

final pendingReportsProvider =
    AsyncNotifierProvider<PendingReportsNotifier, List<QueuedReportDraft>>(
      PendingReportsNotifier.new,
    );

/// Observa conectividade + Wi-Fi: reautentica sessão anônima se o app abriu
/// offline e sincroniza primeiro os textos pendentes e depois as fotos (RNF04).
final reportMediaSyncControllerProvider = Provider<void>((ref) {
  final online = ref.watch(isOnlineProvider).asData?.value ?? false;
  final wifi = ref.watch(isWifiProvider).asData?.value ?? false;
  final pendingDrafts =
      ref.watch(pendingReportsProvider).asData?.value ?? const [];
  final pendingPhotos =
      ref.watch(pendingPhotoIdsProvider).asData?.value ?? const <String>{};

  if (online) {
    unawaited(ref.read(anonymousAuthServiceProvider).ensureSignedIn());
  }
  if (online && wifi) {
    if (pendingDrafts.isNotEmpty) {
      unawaited(ref.read(pendingReportsProvider.notifier).syncNow());
    } else if (pendingPhotos.isNotEmpty) {
      unawaited(ref.read(pendingPhotoIdsProvider.notifier).syncNow());
    }
  }
});

/// Bytes da foto de uma denúncia (coleção `fotos_denuncias`). Só é lida ao
/// abrir o detalhe e é descartada quando ele fecha.
final reportPhotoProvider = FutureProvider.autoDispose
    .family<Uint8List?, String>(
      (ref, photoRef) =>
          ref.watch(reportMediaRepositoryProvider).loadPhoto(photoRef),
    );

/// Grava o cache offline só quando chega uma leitura nova do Firestore, e não
/// a cada recálculo de [reportsProvider] (fila de Wi-Fi, metadados), que
/// serializava todas as denúncias no aparelho repetidas vezes.
final _liveReportsStreamProvider = StreamProvider<List<PollutionReport>>((
  ref,
) {
  final cache = ref.watch(reportsCacheRepositoryProvider);
  return ref.watch(reportRepositoryProvider).watchReports().map((reports) {
    unawaited(cache.saveCached(reports));
    return reports;
  });
});

/// Denúncias disponíveis para o mapa e estatísticas: combina stream do
/// Firestore, cache offline local e rascunhos na fila de Wi-Fi.
final reportsProvider = Provider<AsyncValue<List<PollutionReport>>>((ref) {
  final liveAsync = ref.watch(_liveReportsStreamProvider);
  final pendingDrafts =
      ref.watch(pendingReportsProvider).asData?.value ?? const [];

  final live = liveAsync.asData?.value;

  final cached = ref.watch(_cachedReportsFutureProvider).asData?.value;
  final base = live ?? cached;
  if (base == null) {
    return liveAsync;
  }

  final byId = <String, PollutionReport>{
    for (final r in base) r.id: r,
    for (final draft in pendingDrafts)
      draft.id: PollutionReport(
        id: draft.id,
        category: draft.category,
        createdAt: draft.createdAt,
        latitude: draft.latitude,
        longitude: draft.longitude,
        geohash: '',
        exifRemoved: draft.exifRemoved,
        isPendingSync: true,
      ),
  };
  final merged = byId.values.toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return AsyncData(merged);
});

final _cachedReportsFutureProvider = FutureProvider<List<PollutionReport>>(
  (ref) => ref.read(reportsCacheRepositoryProvider).loadCached(),
);

/// Centro padrão neutro caso o usuário nunca tenha concedido GPS nem buscado.
const _fallbackCenter = (latitude: -10.9472, longitude: -37.0731);

typedef MapCenter = ({
  double latitude,
  double longitude,
  bool isUserLocation,
  double? accuracyMeters,
});

final mapCenterProvider = Provider<MapCenter>((ref) {
  final precise = ref.watch(mapUserPositionProvider).valueOrNull;
  if (precise != null) {
    return (
      latitude: precise.latitude,
      longitude: precise.longitude,
      isUserLocation: true,
      accuracyMeters: precise.accuracyMeters,
    );
  }
  final home = ref.watch(homeLocationProvider).valueOrNull;
  if (home != null) {
    return (
      latitude: home.latitude,
      longitude: home.longitude,
      isUserLocation: true,
      accuracyMeters: null,
    );
  }
  return (
    latitude: _fallbackCenter.latitude,
    longitude: _fallbackCenter.longitude,
    isUserLocation: false,
    accuracyMeters: null,
  );
});

/// Denúncias ativas, dentro do prazo de 30 dias e sem excesso de spam.
final mapReportsProvider = Provider<List<MapReport>>((ref) {
  final reports = ref.watch(reportsProvider).asData?.value ?? const [];
  final position = ref.watch(mapCenterProvider);
  final center = (latitude: position.latitude, longitude: position.longitude);
  final now = DateTime.now();

  return [
    for (final report in reports)
      if (report.isVisibleOnMap(now))
        toMapReport(report, center: center, now: now),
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
  return MapReport(
    id: report.id,
    category: report.category,
    title: _titleFor(report.category),
    neighborhood: _coordinatesLabel(report.latitude, report.longitude),
    distanceText: formatDistance(meters),
    timeLabel: formatElapsed(now.difference(report.createdAt)),
    createdAt: report.createdAt,
    reportCount: report.confirmations,
    resolutionVotes: report.resolutionVotes,
    spamFlags: report.spamFlags,
    latitude: report.latitude,
    longitude: report.longitude,
    hasPlume: report.category == ReportCategory.queimada,
    photoUrl: report.photoUrl,
    exifRemoved: report.exifRemoved,
    isPhotoHidden: report.isPhotoHidden,
    canFlagPhoto: report.canFlagPhoto,
    isPendingSync: report.isPendingSync,
  );
}

/// Distância no formato brasileiro: "800 m", "6,1 km", "10.313 km".
String formatDistance(double meters) {
  if (meters < 1000) return '${(meters / 10).round() * 10} m';
  final km = meters / 1000;
  if (km < 100) return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
  final digits = km.round().toString();
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return '$grouped km';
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
  ReportCategory.outros => 'Outra ocorrência ambiental',
};

String _coordinatesLabel(double lat, double lng) =>
    '${lat.toStringAsFixed(3)}, ${lng.toStringAsFixed(3)}';

/// Ids das denúncias que este aparelho criou ou já confirmou.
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

  Future<bool> confirmRemote(String reportId) async {
    final uid = await ref.read(anonymousAuthServiceProvider).ensureSignedIn();
    if (uid == null) return false;
    try {
      await ref
          .read(reportRepositoryProvider)
          .confirm(reportId, sessionUid: uid);
      await add(reportId);
      return true;
    } catch (_) {
      return false;
    }
  }
}

final confirmedReportsProvider =
    AsyncNotifierProvider<ConfirmedReportsNotifier, Set<String>>(
      ConfirmedReportsNotifier.new,
    );

/// Fotos que este aparelho já denunciou.
class FlaggedPhotosNotifier extends AsyncNotifier<Set<String>> {
  ReportActionsRepository get _actions =>
      ref.read(reportActionsRepositoryProvider);

  @override
  Future<Set<String>> build() => _actions.loadFlaggedPhotoIds();

  Future<bool> flag(String reportId) async {
    final uid = await ref.read(anonymousAuthServiceProvider).ensureSignedIn();
    if (uid == null) return false;
    try {
      await ref
          .read(reportRepositoryProvider)
          .flagPhoto(reportId, sessionUid: uid);
      final updated = {...state.asData?.value ?? await future, reportId};
      state = AsyncData(updated);
      await _actions.saveFlaggedPhotoIds(updated);
      return true;
    } catch (_) {
      return false;
    }
  }
}

final flaggedPhotosProvider =
    AsyncNotifierProvider<FlaggedPhotosNotifier, Set<String>>(
      FlaggedPhotosNotifier.new,
    );

/// Focos em que este aparelho já votou "Foi resolvido".
class ResolutionVotesNotifier extends AsyncNotifier<Set<String>> {
  ReportActionsRepository get _actions =>
      ref.read(reportActionsRepositoryProvider);

  @override
  Future<Set<String>> build() => _actions.loadResolutionVoteIds();

  Future<bool> vote(String reportId) async {
    final uid = await ref.read(anonymousAuthServiceProvider).ensureSignedIn();
    if (uid == null) return false;
    try {
      await ref
          .read(reportRepositoryProvider)
          .voteResolved(reportId, sessionUid: uid);
      final updated = {...state.asData?.value ?? await future, reportId};
      state = AsyncData(updated);
      await _actions.saveResolutionVoteIds(updated);
      return true;
    } catch (_) {
      return false;
    }
  }
}

final resolutionVotesProvider =
    AsyncNotifierProvider<ResolutionVotesNotifier, Set<String>>(
      ResolutionVotesNotifier.new,
    );

/// Focos sinalizados como falsos ou spam por este aparelho (CRUD D).
class SpamFlagsNotifier extends AsyncNotifier<Set<String>> {
  ReportActionsRepository get _actions =>
      ref.read(reportActionsRepositoryProvider);

  @override
  Future<Set<String>> build() => _actions.loadSpamFlagIds();

  Future<bool> flag(String reportId) async {
    final uid = await ref.read(anonymousAuthServiceProvider).ensureSignedIn();
    if (uid == null) return false;
    try {
      await ref
          .read(reportRepositoryProvider)
          .flagSpam(reportId, sessionUid: uid);
      final updated = {...state.asData?.value ?? await future, reportId};
      state = AsyncData(updated);
      await _actions.saveSpamFlagIds(updated);
      return true;
    } catch (_) {
      return false;
    }
  }
}

final spamFlagsProvider =
    AsyncNotifierProvider<SpamFlagsNotifier, Set<String>>(
      SpamFlagsNotifier.new,
    );
