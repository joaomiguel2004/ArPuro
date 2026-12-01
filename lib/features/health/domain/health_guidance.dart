import '../../home/domain/air_quality.dart';
import '../../profile/domain/app_settings.dart';
import 'breathing_status.dart';

class SeasonalAlertSummary {
  final String headline;
  final String subtitle;

  const SeasonalAlertSummary({
    required this.headline,
    required this.subtitle,
  });
}

class FriendlyHealthBanner {
  final String title;
  final String description;

  const FriendlyHealthBanner({
    required this.title,
    required this.description,
  });
}

/// Traduz a faixa do ar para uma mensagem direta e amigável (sem termos
/// técnicos como subíndice ou siglas de poluentes) no alerta da aba Saúde.
FriendlyHealthBanner buildFriendlyHealthBanner(HomeAirQuality reading) {
  final worsensSoon =
      reading.band == AirQualityBand.good &&
      _forecastWorsensWithin6Hours(reading);

  final (title, baseDescription) = worsensSoon
      ? (
          'Ar Limpo Agora',
          'O ar está bom no momento, mas a previsão indica piora nas próximas 6 horas. Planeje atividades ao ar livre.',
        )
      : switch (reading.band) {
          AirQualityBand.good => (
            'Ar Limpo & Seguro',
            'Nenhuma restrição para asmáticos e idosos nas próximas 6 horas.',
          ),
          AirQualityBand.moderate => (
            'Atenção Moderada',
            'Pessoas com asma, crianças ou idosos devem observar desconforto ao ar livre.',
          ),
          AirQualityBand.poor => (
            'Cuidado ao Sair',
            'Reduza esforços ao ar livre e mantenha seu alívio respiratório por perto.',
          ),
          AirQualityBand.veryPoor => (
            'Ar Prejudicial à Saúde',
            'Evite atividades ao ar livre e prefira permanecer em locais fechados e arejados.',
          ),
          AirQualityBand.severe => (
            'Alerta Crítico de Ar',
            'Evite sair sem necessidade, feche janelas e procure ajuda se sentir falta de ar.',
          ),
        };

  final description = reading.isStale
      ? '$baseDescription Exibindo a última leitura salva.'
      : baseDescription;
  return FriendlyHealthBanner(title: title, description: description);
}

bool _forecastWorsensWithin6Hours(HomeAirQuality reading) {
  final limit = reading.observedAt.add(const Duration(hours: 6));
  for (final point in reading.forecast) {
    if (!point.time.isAfter(reading.observedAt)) continue;
    if (point.time.isAfter(limit)) continue;
    if (point.band.index >= AirQualityBand.moderate.index) {
      return true;
    }
  }
  return false;
}

/// Gera a lista de recomendações do dia combinando o IQAr atual, os grupos
/// sensíveis ativados no Perfil e os sintomas informados no check-in diário.
List<AirQualityRecommendation> buildPersonalizedRecommendations({
  required HomeAirQuality reading,
  required AppSettings settings,
}) {
  final items = <AirQualityRecommendation>[...reading.recommendations];
  final elevatedRisk = reading.band.index >= AirQualityBand.moderate.index;

  if (settings.breathingStatus == BreathingStatus.cough) {
    items.add(
      AirQualityRecommendation(
        category: 'symptom',
        title: 'Atenção à Tosse Hoje',
        description: elevatedRisk
            ? 'Evite fumaça e poeira, mantenha sua medicação por perto e procure atendimento se a tosse persistir.'
            : 'Mesmo com o ar favorável, evite gatilhos respiratórios e mantenha seu alívio rápido acessível.',
      ),
    );
  } else if (settings.breathingStatus == BreathingStatus.fatigue) {
    items.add(
      AirQualityRecommendation(
        category: 'symptom',
        title: 'Cansaço Respiratório',
        description: elevatedRisk
            ? 'Suspenda esforços intensos ao ar livre e descanse em ambiente arejado e sem fumaça.'
            : 'Reduza o ritmo dos exercícios hoje e faça pausas para recuperação em locais frescos.',
      ),
    );
  }

  if (settings.healthGroups.contains(HealthGroup.asthmatic)) {
    items.add(
      AirQualityRecommendation(
        category: 'sensitive_groups',
        title: 'Cuidados para Asma',
        description: elevatedRisk
            ? 'Ar exige cautela: mantenha o inalador de resgate sempre por perto e evite vias com tráfego intenso.'
            : 'Índice favorável para asma; leve seu inalador preventivo caso faça exercícios prolongados.',
      ),
    );
  }

  if (settings.healthGroups.contains(HealthGroup.children)) {
    items.add(
      AirQualityRecommendation(
        category: 'sensitive_groups',
        title: 'Proteção para Crianças',
        description: elevatedRisk
            ? 'Prefira brincadeiras em ambientes internos e reforce a oferta de água durante o dia.'
            : 'Atividades externas liberadas para crianças com pausas regulares para hidratação.',
      ),
    );
  }

  if (settings.healthGroups.contains(HealthGroup.elderly)) {
    items.add(
      AirQualityRecommendation(
        category: 'sensitive_groups',
        title: 'Cuidados com Idosos',
        description: elevatedRisk
            ? 'Mantenha janelas fechadas nos horários mais secos e observe qualquer sinal de falta de ar.'
            : 'Ar limpo no momento; caminhadas leves no início da manhã ou fim da tarde são recomendadas.',
      ),
    );
  }

  return items;
}

/// Resumo sazonal conforme o mês atual, preservando o contexto climático local.
SeasonalAlertSummary seasonalSummaryForDate(DateTime date) {
  const months = [
    'Janeiro',
    'Fevereiro',
    'Março',
    'Abril',
    'Maio',
    'Junho',
    'Julho',
    'Agosto',
    'Setembro',
    'Outubro',
    'Novembro',
    'Dezembro',
  ];
  final monthName = months[date.month - 1];

  if (date.month >= 9 && date.month <= 12) {
    return SeasonalAlertSummary(
      headline: '$monthName:\nTemporada Seca',
      subtitle: 'Alerta: Risco alto de\nqueimadas.',
    );
  }
  if (date.month >= 4 && date.month <= 8) {
    return SeasonalAlertSummary(
      headline: '$monthName:\nEstação Úmida',
      subtitle: 'Atenção a umidade elevada\ne inversões térmicas.',
    );
  }
  return SeasonalAlertSummary(
    headline: '$monthName:\nVerão e Calor',
    subtitle: 'Radiação intensa favorece\nozônio no período da tarde.',
  );
}
