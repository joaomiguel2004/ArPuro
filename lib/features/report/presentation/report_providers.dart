import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../home/presentation/home_providers.dart';
import '../data/report_repository.dart';
import '../domain/pollution_report.dart';
import '../domain/report_models.dart';

final reportRepositoryProvider = Provider<ReportRepository>(
  (ref) => FirestoreReportRepository(),
);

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
  final meters = Geolocator.distanceBetween(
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
  static const _key = 'confirmed_report_ids';

  @override
  Future<Set<String>> build() async {
    final preferences = await SharedPreferences.getInstance();
    return (preferences.getStringList(_key) ?? const []).toSet();
  }

  Future<void> add(String reportId) async {
    final updated = {...state.asData?.value ?? await future, reportId};
    state = AsyncData(updated);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_key, updated.toList());
  }
}

final confirmedReportsProvider =
    AsyncNotifierProvider<ConfirmedReportsNotifier, Set<String>>(
      ConfirmedReportsNotifier.new,
    );
