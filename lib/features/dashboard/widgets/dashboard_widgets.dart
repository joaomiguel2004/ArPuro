import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../report/domain/report_models.dart';
import '../../report/widgets/report_category_ui.dart';
import '../domain/public_dashboard_stats.dart';

/// Moldura padrão dos cartões do painel (mesmo estilo da aba Saúde).
class DashboardCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget child;

  const DashboardCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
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
                  color: AppColors.greenBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: AppColors.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMain,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

/// Quatro números principais: total, ativos, resolvidos e taxa de resolução.
class DashboardSummaryGrid extends StatelessWidget {
  final PublicDashboardStats stats;

  const DashboardSummaryGrid({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final rate = (stats.resolutionRate * 100).round();
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _SummaryTile(
                value: '${stats.total}',
                label: 'Focos notificados',
                color: AppColors.textMain,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SummaryTile(
                value: '${stats.active}',
                label: 'Ativos no mapa',
                color: AppColors.danger,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _SummaryTile(
                value: '${stats.resolved}',
                label: 'Resolvidos',
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SummaryTile(
                value: '$rate%',
                label: 'Taxa de resolução',
                color: AppColors.primaryDark,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _SummaryTile({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Barras horizontais com a contagem de cada categoria, na cor do marcador
/// usado no mapa.
class DashboardCategoryBars extends StatelessWidget {
  final Map<ReportCategory, int> byCategory;

  const DashboardCategoryBars({super.key, required this.byCategory});

  @override
  Widget build(BuildContext context) {
    final entries = byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxCount = entries.fold<int>(0, (m, e) => math.max(m, e.value));

    return Column(
      children: [
        for (final entry in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Icon(entry.key.icon, size: 18, color: entry.key.markerColor),
                const SizedBox(width: 8),
                SizedBox(
                  width: 104,
                  child: Text(
                    entry.key.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMain,
                    ),
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: maxCount == 0 ? 0 : entry.value / maxCount,
                      minHeight: 10,
                      backgroundColor: AppColors.subtleBg,
                      valueColor: AlwaysStoppedAnimation(entry.key.markerColor),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 28,
                  child: Text(
                    '${entry.value}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textMain,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Gráfico de barras nativo (`CustomPaint`) com os focos notificados ao
/// longo do período.
class DashboardTimelineChart extends StatelessWidget {
  final List<DashboardBucket> buckets;
  final DashboardTimelineUnit unit;

  const DashboardTimelineChart({
    super.key,
    required this.buckets,
    required this.unit,
  });

  static String _two(int n) => n.toString().padLeft(2, '0');

  String _label(DashboardBucket bucket) => switch (unit) {
    DashboardTimelineUnit.hours => '${_two(bucket.start.hour)}h',
    DashboardTimelineUnit.days || DashboardTimelineUnit.weeks =>
      '${_two(bucket.start.day)}/${_two(bucket.start.month)}',
  };

  @override
  Widget build(BuildContext context) {
    final maxCount = buckets.fold<int>(0, (m, b) => math.max(m, b.count));
    return Column(
      children: [
        SizedBox(
          height: 140,
          width: double.infinity,
          child: CustomPaint(
            painter: _BarsPainter(
              counts: [for (final b in buckets) b.count],
              maxCount: maxCount,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final bucket in buckets)
              Expanded(
                child: Text(
                  _label(bucket),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textLight,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _BarsPainter extends CustomPainter {
  final List<int> counts;
  final int maxCount;

  _BarsPainter({required this.counts, required this.maxCount});

  @override
  void paint(Canvas canvas, Size size) {
    const labelSpace = 16.0;
    final chartHeight = size.height - labelSpace;
    final grid = Paint()
      ..color = AppColors.surfaceBorder
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      grid,
    );
    if (counts.isEmpty) return;

    final slot = size.width / counts.length;
    final barWidth = math.min(28.0, slot * 0.6);
    final bar = Paint()..color = AppColors.primary;

    for (var i = 0; i < counts.length; i++) {
      final count = counts[i];
      final height = maxCount == 0 ? 0.0 : chartHeight * count / maxCount;
      final left = slot * i + (slot - barWidth) / 2;
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(left, size.height - height, barWidth, height),
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(6),
      );
      if (count > 0) canvas.drawRRect(rect, bar);

      final text = TextPainter(
        text: TextSpan(
          text: '$count',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: count > 0 ? AppColors.textMain : AppColors.textLight,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(
        canvas,
        Offset(
          slot * i + (slot - text.width) / 2,
          size.height - height - text.height - 2,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) =>
      old.maxCount != maxCount || !_sameCounts(old.counts, counts);

  static bool _sameCounts(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Cartão do Perfil que abre o painel em tela cheia.
class DashboardEntryCard extends StatelessWidget {
  final VoidCallback onTap;

  const DashboardEntryCard({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.surfaceBorder),
          ),
          child: const Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.greenBg,
                child: Icon(
                  Icons.account_balance_outlined,
                  color: AppColors.primary,
                ),
              ),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Painel para gestores',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMain,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Estatísticas públicas das notificações e exportação em PDF/CSV',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: AppColors.textLight),
            ],
          ),
        ),
      ),
    );
  }
}
