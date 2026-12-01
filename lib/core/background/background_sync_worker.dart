import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../../features/home/data/air_quality_cache.dart';
import '../../features/home/data/air_quality_repository.dart';
import '../../features/home/data/local_risk_alert_service.dart';
import '../../features/home/domain/home_location.dart';
import '../../features/profile/data/settings_repository.dart';
import '../../features/report/data/report_media_repository.dart';
import '../../features/report/data/report_repository.dart';
import '../../features/report/domain/pollution_report.dart';
import '../../firebase_options.dart';
import '../auth/anonymous_auth_service.dart';
import '../security/app_check_service.dart';

@pragma('vm:entry-point')
void arpuroCallbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    try {
      WidgetsFlutterBinding.ensureInitialized();
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      await AppCheckService.activateSafely();

      switch (taskName) {
        case BackgroundSyncWorker.syncPendingTaskName:
        case BackgroundSyncWorker.syncPendingOneOffTaskName:
          return await BackgroundSyncWorker.runPendingSync();
        case BackgroundSyncWorker.airRiskCheckTaskName:
          return await BackgroundSyncWorker.runAirRiskCheck();
        default:
          return true;
      }
    } catch (_) {
      return false;
    }
  });
}

/// Coordena tarefas em segundo plano via WorkManager no Android:
/// 1) sincroniza denúncias + fotos aguardando Wi-Fi mesmo com o app fechado (RNF04);
/// 2) renova o cache do IQAr e verifica a piora do ar na região salva a cada
///    hora, conforme o nível de alerta escolhido no Perfil (RF12).
class BackgroundSyncWorker {
  static const syncPendingUniqueName = 'arpuro_wifi_sync_periodic';
  static const syncPendingOneOffUniqueName = 'arpuro_wifi_sync_immediate';
  static const syncPendingTaskName = 'arpuro.syncPendingReportsWifi';
  static const syncPendingOneOffTaskName = 'arpuro.syncPendingReportsWifiOnce';

  static const airRiskCheckUniqueName = 'arpuro_air_risk_check';
  static const airRiskCheckTaskName = 'arpuro.checkCriticalAirRisk';

  static const _latKey = 'home_location_latitude';
  static const _lngKey = 'home_location_longitude';
  static const _timeKey = 'home_location_time';

  static Future<void> initializeAndSchedule() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Workmanager().initialize(arpuroCallbackDispatcher);
      await Workmanager().registerPeriodicTask(
        syncPendingUniqueName,
        syncPendingTaskName,
        frequency: const Duration(minutes: 15),
        constraints: Constraints(networkType: NetworkType.unmetered),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
      // Atualização em segundo plano: a cada hora renova o cache do IQAr
      // (validade de 30 min) e verifica piora do ar para os alertas.
      // `update` aplica a nova frequência em quem já tinha a tarefa agendada.
      await Workmanager().registerPeriodicTask(
        airRiskCheckUniqueName,
        airRiskCheckTaskName,
        frequency: const Duration(hours: 1),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      );
    } catch (error) {
      debugPrint('WorkManager indisponível neste ambiente: $error');
    }
  }

  static Future<void> scheduleImmediateWifiSync() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Workmanager().registerOneOffTask(
        syncPendingOneOffUniqueName,
        syncPendingOneOffTaskName,
        constraints: Constraints(networkType: NetworkType.unmetered),
        existingWorkPolicy: ExistingWorkPolicy.replace,
      );
    } catch (_) {
      // Ambiente sem canal WorkManager ativo (ex.: testes).
    }
  }

  static Future<bool> runPendingSync() async {
    final connections = await Connectivity().checkConnectivity();
    final isWifi =
        connections.contains(ConnectivityResult.wifi) ||
        connections.contains(ConnectivityResult.ethernet);
    if (!isWifi) return false;

    final uid = await FirebaseAnonymousAuthService().ensureSignedIn();
    if (uid == null) return false;

    final pendingRepo = LocalPendingReportsRepository();
    final reportRepo = FirestoreReportRepository();
    final mediaRepo = FirebaseReportMediaRepository();

    final drafts = await pendingRepo.loadPending();
    for (final draft in drafts) {
      await reportRepo.create(
        NewReportInput(
          category: draft.category,
          createdAt: draft.createdAt,
          latitude: draft.latitude,
          longitude: draft.longitude,
          exifRemoved: draft.exifRemoved,
        ),
        reportId: draft.id,
        awaitServerCommit: true,
      );
      await pendingRepo.remove(draft.id);
    }

    var stillOnWifi = true;
    await mediaRepo.syncPendingUploads(
      canContinue: () => stillOnWifi,
      onUploaded: (reportId, photoUrl) async {
        await reportRepo.attachPhoto(
          reportId: reportId,
          photoUrl: photoUrl,
          awaitServerCommit: true,
        );
        final currentConnections = await Connectivity().checkConnectivity();
        stillOnWifi =
            currentConnections.contains(ConnectivityResult.wifi) ||
            currentConnections.contains(ConnectivityResult.ethernet);
      },
    );

    final remainingDrafts = await pendingRepo.loadPending();
    final remainingPhotos = await mediaRepo.loadPendingUploads();
    return remainingDrafts.isEmpty && remainingPhotos.isEmpty;
  }

  static Future<bool> runAirRiskCheck() async {
    final settings = await const LocalSettingsRepository().load();
    if (!settings.notificationsEnabled) return true;

    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble(_latKey);
    final lng = prefs.getDouble(_lngKey);
    if (lat == null || lng == null) return true;

    final timeMs = prefs.getInt(_timeKey);
    final location = HomeLocation(
      latitude: lat,
      longitude: lng,
      isLastKnown: true,
      positionTime: timeMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(timeMs),
    );

    final client = http.Client();
    try {
      final repo = CachedAirQualityRepository(
        OpenMeteoAirQualityDataSource(client: client),
        cache: const AirQualityCache(),
      );
      final reading = await repo.getCurrent(location);
      await LocalRiskAlertService().notifyIfRiskAtLeast(
        reading,
        minRisk: settings.alertMinRisk,
      );
      return true;
    } catch (_) {
      return true;
    } finally {
      client.close();
    }
  }
}
