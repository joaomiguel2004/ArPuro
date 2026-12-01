import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../profile/widgets/export_button.dart';
import '../../report/domain/report_models.dart';
import '../../report/widgets/report_category_ui.dart';
import '../domain/public_dashboard_stats.dart';
import '../widgets/dashboard_widgets.dart';
import 'dashboard_providers.dart';

/// Painel consolidado para órgãos públicos (Aditivo Unidade II), aberto pelo
/// Perfil. Mostra estatísticas públicas e anônimas das notificações e reúne
/// a exportação dos dados em PDF/CSV para prefeituras.
class PublicDashboardScreen extends ConsumerWidget {
  const PublicDashboardScreen({super.key});

  static const _ranges = [
    ReportTimeRange.last24h,
    ReportTimeRange.last7Days,
    ReportTimeRange.last30Days,
    ReportTimeRange.all,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(dashboardRangeProvider);
    final statsAsync = ref.watch(publicDashboardStatsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'Voltar',
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.surfaceBorder),
                        ),
                        child: const Icon(
                          Icons.arrow_back,
                          size: 20,
                          color: AppColors.textMain,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Text(
                      'Painel para gestores',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMain,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: _PeriodSelector(
                selected: range,
                options: _ranges,
                onSelected: (option) =>
                    ref.read(dashboardRangeProvider.notifier).state = option,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: statsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => const _DashboardMessage(
                  icon: Icons.cloud_off_outlined,
                  text: 'Não foi possível carregar as notificações agora. Tente de novo quando houver conexão.',
                ),
                data: (stats) => _DashboardBody(stats: stats, range: range),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Seletor de período em 4 partes iguais com rótulos curtos ("24 h",
/// "7 dias"...), que cabe inteiro em telas de 320 dp sem rolar para o lado.
class _PeriodSelector extends StatelessWidget {
  final ReportTimeRange selected;
  final List<ReportTimeRange> options;
  final ValueChanged<ReportTimeRange> onSelected;

  const _PeriodSelector({
    required this.selected,
    required this.options,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.subtleBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(
              child: Semantics(
                button: true,
                selected: option == selected,
                label: option.label,
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: () => onSelected(option),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: option == selected
                          ? AppColors.primary
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      option.shortLabel,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: option == selected
                            ? Colors.white
                            : AppColors.textMain,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  final PublicDashboardStats stats;
  final ReportTimeRange range;

  const _DashboardBody({required this.stats, required this.range});

  String get _timelineSubtitle => switch (range) {
    ReportTimeRange.last24h => 'Focos notificados a cada 4 horas',
    ReportTimeRange.last7Days => 'Focos notificados por dia',
    ReportTimeRange.last30Days => 'Focos notificados a cada 5 dias',
    ReportTimeRange.all => 'Focos notificados por semana (últimas 8)',
  };

  @override
  Widget build(BuildContext context) {
    final top = stats.topCategory;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Dados públicos e anônimos enviados pela comunidade. Nenhuma denúncia guarda nome ou identificação de quem notificou.',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 16),
          DashboardSummaryGrid(stats: stats),
          const SizedBox(height: 16),
          if (top != null) ...[
            _Highlight(
              icon: top.icon,
              color: top.markerColor,
              text:
                  'Problema mais notificado: ${top.label} (${stats.byCategory[top]} de ${stats.total} focos).',
            ),
            const SizedBox(height: 16),
          ],
          DashboardCard(
            icon: Icons.category_outlined,
            title: 'Focos por categoria',
            subtitle: 'Mesmas cores dos marcadores do mapa',
            child: DashboardCategoryBars(byCategory: stats.byCategory),
          ),
          const SizedBox(height: 16),
          DashboardCard(
            icon: Icons.bar_chart_rounded,
            title: 'Evolução das notificações',
            subtitle: _timelineSubtitle,
            child: DashboardTimelineChart(
              buckets: stats.timeline,
              unit: stats.timelineUnit,
            ),
          ),
          const SizedBox(height: 16),
          DashboardCard(
            icon: Icons.groups_outlined,
            title: 'Participação da comunidade',
            child: Column(
              children: [
                _InfoRow(
                  label: 'Pessoas que relataram os focos',
                  value: '${stats.confirmations}',
                ),
                _InfoRow(
                  label: 'Expirados sem resolução (30 dias)',
                  value: '${stats.expired}',
                ),
                _InfoRow(
                  label: 'Ocultos como falsos pela comunidade',
                  value: '${stats.hiddenAsSpam}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const ExportButton(),
        ],
      ),
    );
  }
}

class _Highlight extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _Highlight({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textMain,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textMuted,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.textMain,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardMessage extends StatelessWidget {
  final IconData icon;
  final String text;

  const _DashboardMessage({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: AppColors.textLight),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
