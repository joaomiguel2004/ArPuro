import 'air_quality.dart';

/// Contrato para disparo de alertas locais quando o ar piora (RF12 e aditivo:
/// alertas personalizados de piora da qualidade do ar).
abstract class RiskAlertService {
  Future<void> initialize();

  /// Solicita permissão ao sistema após interação explícita do usuário.
  Future<bool> requestPermission();

  /// Dispara notificação local se [reading] for atual e o risco respiratório
  /// estiver em [minRisk] ou acima (nível escolhido pelo usuário no Perfil).
  Future<void> notifyIfRiskAtLeast(
    HomeAirQuality reading, {
    RespiratoryRisk minRisk = RespiratoryRisk.critical,
  });
}

/// Decisão pura: o risco da leitura atual atingiu o nível escolhido?
/// Leituras desatualizadas (cache) nunca disparam alerta.
bool shouldTriggerRiskAlert(
  HomeAirQuality reading, {
  required RespiratoryRisk minRisk,
}) => !reading.isStale && reading.risk.index >= minRisk.index;

/// Decisão pura sobre quando um alerta local crítico deve ser emitido (RF12).
bool shouldTriggerCriticalAlert(HomeAirQuality reading) =>
    shouldTriggerRiskAlert(reading, minRisk: RespiratoryRisk.critical);

/// Permite incluir risco alto quando o usuário marcou grupos sensíveis no Perfil.
bool shouldTriggerRiskAlertForSettings(
  HomeAirQuality reading, {
  bool sensitiveGroupsEnabled = false,
}) => shouldTriggerRiskAlert(
  reading,
  minRisk: sensitiveGroupsEnabled
      ? RespiratoryRisk.high
      : RespiratoryRisk.critical,
);

/// Evita repetir o mesmo aviso: dentro de [cooldown] após o último alerta,
/// só avisa de novo se o risco **piorou** em relação ao último aviso.
bool shouldSendAgain({
  required RespiratoryRisk current,
  required RespiratoryRisk? lastRisk,
  required DateTime? lastSentAt,
  required DateTime now,
  required Duration cooldown,
}) {
  if (lastSentAt == null || lastRisk == null) return true;
  if (now.difference(lastSentAt) >= cooldown) return true;
  return current.index > lastRisk.index;
}
