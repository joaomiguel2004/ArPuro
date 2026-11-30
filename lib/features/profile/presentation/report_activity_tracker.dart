import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../report/domain/pollution_report.dart';
import '../../report/domain/report_models.dart';
import '../../report/presentation/report_providers.dart';
import '../domain/profile_notification.dart';
import 'profile_providers.dart';

/// Denúncias enviadas por este aparelho, atualizadas em tempo real.
final myReportsProvider = StreamProvider<List<PollutionReport>>((ref) {
  final ids = ref.watch(
    userProfileProvider.select((state) => state.asData?.value.myReportIds),
  );
  if (ids == null || ids.isEmpty) return Stream.value(const []);
  return ref.watch(reportRepositoryProvider).watchReportsByIds(ids.toSet());
});

/// Compara as suas denúncias com o último estado visto pelo aparelho e, a
/// cada mudança, gera avisos no Perfil e soma o XP das confirmações.
///
/// Fica ligado enquanto o app está aberto (observado pela `HomeScreen`).
final reportActivityTrackerProvider = Provider<void>((ref) {
  final tracker = ReportActivityTracker(ref);
  ref.listen<AsyncValue<List<PollutionReport>>>(myReportsProvider, (_, next) {
    final reports = next.asData?.value;
    if (reports != null) tracker.enqueue(reports);
  }, fireImmediately: true);
});

class ReportActivityTracker {
  final Ref _ref;

  /// Processa um snapshot por vez para não contar a mesma mudança duas vezes.
  Future<void> _queue = Future.value();

  ReportActivityTracker(this._ref);

  void enqueue(List<PollutionReport> reports) {
    _queue = _queue.then((_) => _process(reports)).catchError((_) {});
  }

  Future<void> _process(List<PollutionReport> reports) async {
    if (reports.isEmpty) return;
    final repository = _ref.read(notificationsRepositoryProvider);
    final tracked = Map.of(await repository.loadTrackedReports());
    final notifications = _ref.read(profileNotificationsProvider.notifier);
    var receivedTotal = 0;
    var changed = false;

    for (final report in reports) {
      // Toda denúncia nasce com 1 relato (o de quem criou).
      final previous =
          tracked[report.id] ??
          const TrackedReportState(confirmations: 1, resolved: false);
      final received = report.confirmations - previous.confirmations;
      final resolvedNow = report.isResolved && !previous.resolved;

      if (received > 0) {
        receivedTotal += received;
        await notifications.add(
          kind: ProfileNotificationKind.reportConfirmed,
          reportId: report.id,
          title: received == 1
              ? 'Alguém confirmou sua denúncia'
              : '$received pessoas confirmaram sua denúncia',
          body:
              '${report.category.label}: agora são '
              '${report.confirmations} relatos.',
        );
      }
      if (resolvedNow) {
        await notifications.add(
          kind: ProfileNotificationKind.reportResolved,
          reportId: report.id,
          title: 'Foco resolvido',
          body:
              'Sua denúncia de ${report.category.label} foi marcada como '
              'resolvida pela comunidade.',
        );
      }

      final current = TrackedReportState(
        // Nunca diminui: ignora leituras antigas do cache offline.
        confirmations: report.confirmations > previous.confirmations
            ? report.confirmations
            : previous.confirmations,
        resolved: previous.resolved || report.isResolved,
      );
      if (!tracked.containsKey(report.id) ||
          current.confirmations != previous.confirmations ||
          current.resolved != previous.resolved) {
        tracked[report.id] = current;
        changed = true;
      }
    }

    if (changed) await repository.saveTrackedReports(tracked);
    if (receivedTotal > 0) {
      await _ref
          .read(userProfileProvider.notifier)
          .registerReceivedValidations(receivedTotal);
    }
  }
}
