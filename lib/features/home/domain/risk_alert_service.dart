import 'air_quality.dart';

/// Contrato para disparo de alertas locais quando o ar atinge nível crítico.
abstract class RiskAlertService {
  Future<void> initialize();

  /// Solicita permissão ao sistema após interação explícita do usuário.
  Future<bool> requestPermission();

  /// Dispara notificação local se [reading] estiver em nível crítico e atual.
  Future<void> notifyIfCritical(HomeAirQuality reading);
}

/// Decisão pura sobre quando um alerta local crítico deve ser emitido (RF12).
bool shouldTriggerCriticalAlert(HomeAirQuality reading) =>
    !reading.isStale && reading.risk == RespiratoryRisk.critical;

/// Permite incluir risco alto quando o usuário marcou grupos sensíveis no Perfil.
bool shouldTriggerRiskAlertForSettings(
  HomeAirQuality reading, {
  bool sensitiveGroupsEnabled = false,
}) =>
    !reading.isStale &&
    (reading.risk == RespiratoryRisk.critical ||
        (sensitiveGroupsEnabled && reading.risk == RespiratoryRisk.high));
