import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/notifications_repository.dart';
import '../domain/profile_notification.dart';

/// Guarda os avisos e o estado das denúncias em `shared_preferences`.
class LocalNotificationsRepository implements NotificationsRepository {
  static const _notificationsKey = 'profile_notifications_v1';
  static const _trackedKey = 'profile_tracked_reports_v1';

  /// Limite de avisos guardados; os mais antigos são descartados.
  static const maxNotifications = 30;

  const LocalNotificationsRepository();

  @override
  Future<List<ProfileNotification>> loadNotifications() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_notificationsKey);
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [for (final item in decoded) ?ProfileNotification.fromJson(item)];
    } on FormatException {
      return const [];
    }
  }

  @override
  Future<void> saveNotifications(
    List<ProfileNotification> notifications,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final kept = notifications.take(maxNotifications);
    await preferences.setString(
      _notificationsKey,
      jsonEncode([for (final item in kept) item.toJson()]),
    );
  }

  @override
  Future<Map<String, TrackedReportState>> loadTrackedReports() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_trackedKey);
    if (raw == null) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      return {
        for (final entry in decoded.entries)
          if (entry.key is String &&
              TrackedReportState.fromJson(entry.value) != null)
            entry.key as String: TrackedReportState.fromJson(entry.value)!,
      };
    } on FormatException {
      return const {};
    }
  }

  @override
  Future<void> saveTrackedReports(
    Map<String, TrackedReportState> states,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _trackedKey,
      jsonEncode({
        for (final entry in states.entries) entry.key: entry.value.toJson(),
      }),
    );
  }
}
