import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/water_attention.dart';

/// Card "Água da torneira" da aba Saúde: indicador de atenção calculado com
/// as denúncias da comunidade e o clima (não é uma medição da água).
class WaterAttentionCard extends StatelessWidget {
  final AsyncValue<WaterAttention> state;

  const WaterAttentionCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final attention = state.asData?.value;
    final color = attention == null
        ? AppColors.textLight
        : Color(attention.level.colorValue);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: attention == null
                      ? AppColors.subtleBg
                      : Color(attention.level.backgroundColorValue),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.water_drop_outlined, size: 18, color: color),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Água da torneira',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMain,
                  ),
                ),
              ),
              if (attention != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Color(attention.level.backgroundColorValue),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        attention.level.label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (attention == null)
            Text(
              state.hasError
                  ? 'Ative a localização para avaliar a água da sua região.'
                  : 'Avaliando a sua região...',
              style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
            )
          else ...[
            Text(
              attention.headline,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textMain,
              ),
            ),
            const SizedBox(height: 8),
            if (attention.reasons.isEmpty)
              const Text(
                'Sem focos de esgoto notificados a até 2 km e sem chuva forte ou calor prolongado recentes.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: AppColors.textMuted,
                ),
              )
            else
              for (final reason in attention.reasons)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 6, right: 8),
                        child: Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          reason,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: AppColors.textMain,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            if (attention.weather == null) ...[
              const SizedBox(height: 4),
              const Text(
                'Clima indisponível agora: avaliado só com as denúncias.',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
            ],
          ],
          const SizedBox(height: 10),
          const Text(
            'Indicador baseado nas denúncias da comunidade e no clima. Não substitui a análise oficial da água.',
            style: TextStyle(
              fontSize: 11,
              height: 1.4,
              color: AppColors.textLight,
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => WaterGuidanceSheet.show(context),
              icon: const Icon(Icons.menu_book_outlined, size: 18),
              label: const Text('Ver orientações'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Orientações de proteção para a água de beber e o contato com córregos.
class WaterGuidanceSheet extends StatelessWidget {
  const WaterGuidanceSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const WaterGuidanceSheet(),
    );
  }

  static const _tips = [
    (
      icon: Icons.local_fire_department_outlined,
      title: 'Filtre ou ferva antes de beber',
      text: 'Prefira água de filtro com vela. Para ferver, deixe a água em fervura por pelo menos 1 minuto e guarde em recipiente limpo e tampado.',
    ),
    (
      icon: Icons.science_outlined,
      title: 'Sem filtro nem fogão',
      text: 'Use 2 gotas de hipoclorito de sódio a 2,5% por litro de água e espere 30 minutos antes de beber.',
    ),
    (
      icon: Icons.water_outlined,
      title: 'Evite córregos e enchentes',
      text: 'Não tenha contato com água de valas, córregos ou enchente, principalmente com feridas na pele: há risco de leptospirose.',
    ),
    (
      icon: Icons.eco_outlined,
      title: 'Água esverdeada em rios e represas',
      text: 'Pode indicar cianobactérias. As toxinas delas não saem com a fervura: não beba e não use para banho.',
    ),
    (
      icon: Icons.cleaning_services_outlined,
      title: 'Cuide da caixa d’água',
      text: 'Mantenha a caixa tampada e lave por dentro a cada 6 meses.',
    ),
    (
      icon: Icons.medical_services_outlined,
      title: 'Quando procurar atendimento',
      text: 'Diarreia, vômitos ou febre depois de beber ou ter contato com água suspeita.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        builder: (context, controller) => SingleChildScrollView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Água segura',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMain,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Como se proteger quando houver esgoto por perto, chuva forte ou calor prolongado.',
                style: TextStyle(fontSize: 13, color: AppColors.textMuted),
              ),
              const SizedBox(height: 16),
              for (final tip in _tips)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.greenBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          tip.icon,
                          size: 18,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tip.title,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textMain,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tip.text,
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.subtleBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'A qualidade da água fornecida na sua casa deve ser informada pela empresa de saneamento na conta de água (Decreto nº 5.440/2005). Em caso de dúvida, procure a empresa ou a vigilância sanitária do município.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: AppColors.textMain,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('Entendi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
