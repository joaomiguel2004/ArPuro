import '../../health/domain/breathing_status.dart';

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
  final bool anonymousByDefault;
  final BreathingStatus breathingStatus;
  final DateTime? breathingUpdatedAt;

  const AppSettings({
    this.healthGroups = const {HealthGroup.asthmatic},
    this.notificationsEnabled = true,
    this.anonymousByDefault = true,
    this.breathingStatus = BreathingStatus.optimal,
    this.breathingUpdatedAt,
  });

  AppSettings copyWith({
    Set<HealthGroup>? healthGroups,
    bool? notificationsEnabled,
    bool? anonymousByDefault,
    BreathingStatus? breathingStatus,
    DateTime? breathingUpdatedAt,
    bool clearBreathingUpdatedAt = false,
  }) {
    return AppSettings(
      healthGroups: healthGroups ?? this.healthGroups,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      anonymousByDefault: anonymousByDefault ?? this.anonymousByDefault,
      breathingStatus: breathingStatus ?? this.breathingStatus,
      breathingUpdatedAt: clearBreathingUpdatedAt
          ? null
          : (breathingUpdatedAt ?? this.breathingUpdatedAt),
    );
  }
}
