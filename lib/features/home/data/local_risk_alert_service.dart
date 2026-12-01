import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/air_quality.dart';
import '../domain/risk_alert_service.dart';

/// Envia notificações locais via [FlutterLocalNotificationsPlugin] quando o IQAr
/// atinge risco crítico, evitando repetições em sequência com cooldown local.
class LocalRiskAlertService implements RiskAlertService {
  static const _channelId = 'arpuro_risk_alerts';
  static const _channelName = 'Alertas de Qualidade do Ar';
  static const _channelDescription =
      'Notificações locais quando o risco respiratório atinge nível crítico.';
  static const _notificationId = 1001;
  static const _cooldown = Duration(hours: 1);
  static const _lastAlertAtKey = 'risk_alert_last_sent_at';
  static const _lastAlertBandKey = 'risk_alert_last_band';
  static const _startupPromptedKey = 'risk_alert_startup_permission_prompted';

  final FlutterLocalNotificationsPlugin _plugin;
  final DateTime Function() _now;
  bool _initialized = false;

  LocalRiskAlertService({
    FlutterLocalNotificationsPlugin? plugin,
    DateTime Function()? now,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _now = now ?? DateTime.now;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestSoundPermission: false,
        requestBadgePermission: false,
      ),
    );

    try {
      await _plugin.initialize(settings: settings);
      await _ensureStartupPermissionOnce();
    } on MissingPluginException {
      // Ambientes sem canal nativo (ex.: testes de widget).
    } on PlatformException {
      // Falha não crítica de inicialização de notificações.
    }
  }

  /// No Android 13+, solicita a permissão `POST_NOTIFICATIONS` automaticamente
  /// uma vez quando o alerta crítico já vem ativado por padrão.
  Future<void> _ensureStartupPermissionOnce() async {
    if (kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_startupPromptedKey) == true) return;
      await prefs.setBool(_startupPromptedKey, true);
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        await androidPlugin?.requestNotificationsPermission();
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        final iosPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        await iosPlugin?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
      }
    } catch (_) {
      // Falha silenciosa em ambientes sem plugin nativo.
    }
  }

  @override
  Future<bool> requestPermission() async {
    await initialize();
    try {
      if (kIsWeb) {
        final webPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              WebFlutterLocalNotificationsPlugin
            >();
        if (webPlugin == null) return false;
        return await webPlugin.requestNotificationsPermission() ?? false;
      }
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return await androidPlugin?.requestNotificationsPermission() ?? true;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final iosPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        return await iosPlugin?.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            true;
      }
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
    return false;
  }

  @override
  Future<void> notifyIfCritical(
    HomeAirQuality reading, {
    bool allowHighForSensitiveGroups = false,
  }) async {
    final shouldTrigger = allowHighForSensitiveGroups
        ? shouldTriggerRiskAlertForSettings(
            reading,
            sensitiveGroupsEnabled: true,
          )
        : shouldTriggerCriticalAlert(reading);
    if (!shouldTrigger) return;
    await initialize();

    final preferences = await SharedPreferences.getInstance();
    final now = _now();
    final lastSentRaw = preferences.getString(_lastAlertAtKey);
    final lastBand = preferences.getString(_lastAlertBandKey);
    final lastSent = lastSentRaw == null
        ? null
        : DateTime.tryParse(lastSentRaw);

    if (lastSent != null &&
        now.difference(lastSent) < _cooldown &&
        lastBand == reading.band.name) {
      return;
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentSound: true,
      ),
    );

    try {
      await _plugin.show(
        id: _notificationId,
        title: 'Alerta Crítico de Qualidade do Ar',
        body:
            'IQAr ${reading.index} (${reading.band.label}) em ${reading.locationLabel}. ${reading.riskGuidance}',
        notificationDetails: details,
        payload: 'air_quality_critical',
      );
      await preferences.setString(_lastAlertAtKey, now.toIso8601String());
      await preferences.setString(_lastAlertBandKey, reading.band.name);
    } on MissingPluginException {
      // Sem implementação nativa no ambiente atual.
    } on PlatformException {
      // Permissão negada ou serviço indisponível no aparelho.
    }
  }
}
