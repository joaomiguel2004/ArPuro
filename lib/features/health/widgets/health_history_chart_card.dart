import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/breathing_status.dart';
import '../domain/daily_health_entry.dart';

/// Gráfico nativo em `CustomPaint` com histórico diário de IQAr e check-ins
/// respiratórios registrados no aparelho (Aditivo Unidade II).
class HealthHistoryChartCard extends StatelessWidget {
  final List<DailyHealthEntry> entries;

  const HealthHistoryChartCard({super.key, required this.entries});

  @override
  Widget build(BuildContext context) {
    final recent = entries.length <= 14
        ? entries
        : entries.sublist(entries.length - 14);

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
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.bar_chart_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Histórico Diário e Sintomas',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMain,
                      ),
                    ),
                    Text(
                      'Evolução do IQAr e seu check-in respiratório',
                      style: TextStyle(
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
          if (recent.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Seu histórico diário aparecerá aqui conforme o app registra a qualidade do ar e seus sintomas ao longo dos dias.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: AppColors.textMuted,
                ),
              ),
            )
          else ...[
            SizedBox(
              height: 148,
              width: double.infinity,
              child: CustomPaint(
                painter: _DailyIqarChartPainter(entries: recent),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final entry in recent)
                  Flexible(
                    child: Column(
                      children: [
                        Text(
                          _symptomEmoji(entry.breathingStatus),
                          style: const TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${entry.date.day.toString().padLeft(2, '0')}/${entry.date.month.toString().padLeft(2, '0')}',
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: const [
                _LegendDot(color: AppColors.primary, label: 'Boa (0-40)'),
                _LegendDot(color: AppColors.warning, label: 'Moderada (41-80)'),
                _LegendDot(color: Color(0xFFEA580C), label: 'Ruim (81-120)'),
                _LegendDot(color: AppColors.danger, label: 'Crítica (>120)'),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static String _symptomEmoji(BreathingStatus? status) => switch (status) {
    BreathingStatus.optimal => '😌',
    BreathingStatus.fatigue => '😮‍💨',
    BreathingStatus.cough => '😷',
    null => '·',
  };
}

class _DailyIqarChartPainter extends CustomPainter {
  final List<DailyHealthEntry> entries;

  const _DailyIqarChartPainter({required this.entries});

  @override
  void paint(Canvas canvas, Size size) {
    if (entries.isEmpty) return;

    final maxScale = math.max<double>(
      100,
      entries.fold<double>(
        40,
        (best, item) => math.max(best, item.maxIqar.toDouble()),
      ),
    );

    final gridPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 1;

    const chartTop = 18.0;
    final chartBottom = size.height - 6;
    final chartHeight = math.max(20.0, chartBottom - chartTop);

    for (final ratio in [0.0, 0.5, 1.0]) {
      final y = chartBottom - chartHeight * ratio;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final slotWidth = size.width / entries.length;
    final barWidth = math.min(24.0, slotWidth * 0.56);

    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final ratio = (entry.maxIqar / maxScale).clamp(0.06, 1.0);
      final barHeight = chartHeight * ratio;
      final centerX = slotWidth * i + slotWidth / 2;
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(
          centerX - barWidth / 2,
          chartBottom - barHeight,
          barWidth,
          barHeight,
        ),
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(6),
      );

      final barPaint = Paint()..color = _colorForIqar(entry.maxIqar);
      canvas.drawRRect(rect, barPaint);

      final textPainter = TextPainter(
        text: TextSpan(
          text: '${entry.maxIqar}',
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: AppColors.textMain,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(
        canvas,
        Offset(
          centerX - textPainter.width / 2,
          math.max(0, chartBottom - barHeight - textPainter.height - 2),
        ),
      );
    }
  }

  static Color _colorForIqar(int iqar) {
    if (iqar <= 40) return AppColors.primary;
    if (iqar <= 80) return AppColors.warning;
    if (iqar <= 120) return const Color(0xFFEA580C);
    return AppColors.danger;
  }

  @override
  bool shouldRepaint(covariant _DailyIqarChartPainter oldDelegate) =>
      oldDelegate.entries != entries;
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}
