import 'breathing_status.dart';

/// Registro diário local combinando o maior IQAr observado na região e o
/// sintoma respiratório informado no check-in do usuário.
class DailyHealthEntry {
  final String dateKey;
  final DateTime date;
  final int maxIqar;
  final int lastIqar;
  final String dominantPollutant;
  final String locationLabel;
  final BreathingStatus? breathingStatus;

  const DailyHealthEntry({
    required this.dateKey,
    required this.date,
    required this.maxIqar,
    required this.lastIqar,
    required this.dominantPollutant,
    required this.locationLabel,
    this.breathingStatus,
  });

  DailyHealthEntry copyWith({
    int? maxIqar,
    int? lastIqar,
    String? dominantPollutant,
    String? locationLabel,
    BreathingStatus? breathingStatus,
  }) {
    return DailyHealthEntry(
      dateKey: dateKey,
      date: date,
      maxIqar: maxIqar ?? this.maxIqar,
      lastIqar: lastIqar ?? this.lastIqar,
      dominantPollutant: dominantPollutant ?? this.dominantPollutant,
      locationLabel: locationLabel ?? this.locationLabel,
      breathingStatus: breathingStatus ?? this.breathingStatus,
    );
  }

  static String keyForDate(DateTime date) {
    final local = date.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

/// Contrato local do histórico diário de saúde (RNF02: armazenado no aparelho).
abstract interface class HealthHistoryRepository {
  Future<List<DailyHealthEntry>> loadEntries();

  Future<List<DailyHealthEntry>> recordAirQuality({
    required DateTime date,
    required int iqar,
    required String dominantPollutant,
    required String locationLabel,
  });

  Future<List<DailyHealthEntry>> recordSymptom({
    required DateTime date,
    required BreathingStatus status,
  });
}
