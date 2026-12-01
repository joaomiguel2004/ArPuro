import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../health/domain/breathing_status.dart';
import '../../health/presentation/health_providers.dart';
import '../../home/domain/air_quality.dart';
import '../data/settings_repository.dart';
import '../domain/app_settings.dart';
import '../domain/settings_repository.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => const LocalSettingsRepository(),
);

final appSettingsProvider =
    AsyncNotifierProvider<AppSettingsNotifier, AppSettings>(
      AppSettingsNotifier.new,
    );

class AppSettingsNotifier extends AsyncNotifier<AppSettings> {
  @override
  Future<AppSettings> build() => ref.watch(settingsRepositoryProvider).load();

  Future<void> toggleHealthGroup(HealthGroup group) async {
    final current = await _currentSettings();
    final updatedGroups = Set<HealthGroup>.from(current.healthGroups);
    if (!updatedGroups.add(group)) {
      updatedGroups.remove(group);
    }
    await _saveAndEmit(current.copyWith(healthGroups: updatedGroups));
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    final current = await _currentSettings();
    await _saveAndEmit(current.copyWith(notificationsEnabled: enabled));
  }

  Future<void> setAlertMinRisk(RespiratoryRisk risk) async {
    final current = await _currentSettings();
    await _saveAndEmit(current.copyWith(alertMinRisk: risk));
  }

  Future<void> setAnonymousByDefault(bool enabled) async {
    final current = await _currentSettings();
    await _saveAndEmit(current.copyWith(anonymousByDefault: enabled));
  }

  Future<void> setBreathingStatus(BreathingStatus status) async {
    final current = await _currentSettings();
    await _saveAndEmit(
      current.copyWith(
        breathingStatus: status,
        breathingUpdatedAt: DateTime.now(),
      ),
    );
    unawaited(ref.read(healthHistoryProvider.notifier).recordSymptom(status));
  }

  Future<AppSettings> _currentSettings() async {
    return state.asData?.value ??
        await ref.read(settingsRepositoryProvider).load();
  }

  Future<void> _saveAndEmit(AppSettings next) async {
    state = AsyncData(next);
    await ref.read(settingsRepositoryProvider).save(next);
  }
}
