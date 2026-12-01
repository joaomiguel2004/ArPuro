import '../../health/domain/breathing_status.dart';
import '../../home/domain/air_quality.dart';

/// Grupos sensíveis exibidos no Perfil de Saúde do usuário.
enum HealthGroup {
  asthmatic('Asmático'),
  children('Crianças'),
  elderly('Idosos');

  final String label;
  const HealthGroup(this.label);

  static HealthGroup? tryParse(String name) {
    for (final group in HealthGroup.values) {
      if (group.name == name) return group;
    }
    return null;
  }
}

/// Preferências locais de saúde, notificações e privacidade do app.
class AppSettings {
  final Set<HealthGroup> healthGroups;
  final bool notificationsEnabled;

  /// A partir de qual risco respiratório o usuário quer ser avisado
  /// (alertas personalizados de piora da qualidade do ar).
  final RespiratoryRisk alertMinRisk;
  final bool anonymousByDefault;
  final BreathingStatus breathingStatus;
  final DateTime? breathingUpdatedAt;

  const AppSettings({
    this.healthGroups = const {HealthGroup.asthmatic},
    this.notificationsEnabled = true,
    this.alertMinRisk = defaultAlertMinRisk,
    this.anonymousByDefault = true,
    this.breathingStatus = BreathingStatus.optimal,
    this.breathingUpdatedAt,
  });

  /// Padrão "Alto": o perfil começa marcado como asmático, grupo sensível.
  static const defaultAlertMinRisk = RespiratoryRisk.high;

  AppSettings copyWith({
    Set<HealthGroup>? healthGroups,
    bool? notificationsEnabled,
    RespiratoryRisk? alertMinRisk,
    bool? anonymousByDefault,
    BreathingStatus? breathingStatus,
    DateTime? breathingUpdatedAt,
    bool clearBreathingUpdatedAt = false,
  }) {
    return AppSettings(
      healthGroups: healthGroups ?? this.healthGroups,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      alertMinRisk: alertMinRisk ?? this.alertMinRisk,
      anonymousByDefault: anonymousByDefault ?? this.anonymousByDefault,
      breathingStatus: breathingStatus ?? this.breathingStatus,
      breathingUpdatedAt: clearBreathingUpdatedAt
          ? null
          : (breathingUpdatedAt ?? this.breathingUpdatedAt),
    );
  }
}
