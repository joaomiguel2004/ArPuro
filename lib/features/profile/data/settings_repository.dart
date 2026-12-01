import 'package:shared_preferences/shared_preferences.dart';

import '../../health/domain/breathing_status.dart';
import '../../home/domain/air_quality.dart';
import '../domain/app_settings.dart';
import '../domain/settings_repository.dart';

/// Salva preferências de saúde, notificações e anonimato localmente.
class LocalSettingsRepository implements SettingsRepository {
  static const _healthGroupsKey = 'settings_health_groups';
  static const _notificationsEnabledKey = 'settings_notifications_enabled';
  static const _alertMinRiskKey = 'settings_alert_min_risk';
  static const _anonymousByDefaultKey = 'settings_anonymous_by_default';
  static const _breathingStatusKey = 'settings_breathing_status';
  static const _breathingUpdatedAtKey = 'settings_breathing_updated_at';

  final DateTime Function() _now;

  const LocalSettingsRepository({DateTime Function()? now})
    : _now = now ?? DateTime.now;

  @override
  Future<AppSettings> load() async {
    final preferences = await SharedPreferences.getInstance();

    final storedGroups = preferences.getStringList(_healthGroupsKey);
    final healthGroups = storedGroups == null
        ? const {HealthGroup.asthmatic}
        : storedGroups
              .map(HealthGroup.tryParse)
              .whereType<HealthGroup>()
              .toSet();

    final notificationsEnabled =
        preferences.getBool(_notificationsEnabledKey) ?? true;
    final anonymousByDefault =
        preferences.getBool(_anonymousByDefaultKey) ?? true;
    final storedAlertRisk = preferences.getString(_alertMinRiskKey);
    final alertMinRisk = RespiratoryRisk.values.firstWhere(
      (risk) => risk.name == storedAlertRisk,
      orElse: () => AppSettings.defaultAlertMinRisk,
    );

    final updatedAtRaw = preferences.getString(_breathingUpdatedAtKey);
    final updatedAt = updatedAtRaw == null
        ? null
        : DateTime.tryParse(updatedAtRaw);
    final isSameDay =
        updatedAt != null && _isSameLocalDay(updatedAt.toLocal(), _now());

    final breathingStatus = isSameDay
        ? BreathingStatus.fromName(preferences.getString(_breathingStatusKey))
        : BreathingStatus.optimal;

    return AppSettings(
      healthGroups: healthGroups,
      notificationsEnabled: notificationsEnabled,
      alertMinRisk: alertMinRisk,
      anonymousByDefault: anonymousByDefault,
      breathingStatus: breathingStatus,
      breathingUpdatedAt: isSameDay ? updatedAt : null,
    );
  }

  @override
  Future<void> save(AppSettings settings) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(
      _healthGroupsKey,
      settings.healthGroups.map((group) => group.name).toList(),
    );
    await preferences.setBool(
      _notificationsEnabledKey,
      settings.notificationsEnabled,
    );
    await preferences.setString(_alertMinRiskKey, settings.alertMinRisk.name);
    await preferences.setBool(
      _anonymousByDefaultKey,
      settings.anonymousByDefault,
    );
    await preferences.setString(
      _breathingStatusKey,
      settings.breathingStatus.name,
    );
    if (settings.breathingUpdatedAt == null) {
      await preferences.remove(_breathingUpdatedAtKey);
    } else {
      await preferences.setString(
        _breathingUpdatedAtKey,
        settings.breathingUpdatedAt!.toIso8601String(),
      );
    }
  }

  static bool _isSameLocalDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
