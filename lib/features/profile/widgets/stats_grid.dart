import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class StatsGrid extends StatelessWidget {
  final int reports;
  final int totalXp;

  /// Denúncias de outras pessoas que você confirmou.
  final int validationsGiven;

  /// Confirmações que as suas denúncias receberam.
  final int validationsReceived;

  const StatsGrid({
    super.key,
    this.reports = 0,
    this.totalXp = 0,
    this.validationsGiven = 0,
    this.validationsReceived = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatBox(
                value: '$reports',
                label: 'Denúncias',
                valueColor: AppColors.textMain,
                bgIcon: Icons.chat_bubble_outline,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatBox(
                value: '$totalXp',
                label: 'XP Total',
                valueColor: AppColors.warning,
                bgIcon: Icons.star_outline_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatBox(
                value: '$validationsReceived',
                label: 'Validações recebidas',
                valueColor: AppColors.primary,
                bgIcon: Icons.verified_outlined,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatBox(
                value: '$validationsGiven',
                label: 'Validações feitas',
                valueColor: AppColors.textMain,
                bgIcon: Icons.visibility_outlined,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  final String value;
  final String label;
  final Color valueColor;
  final IconData bgIcon;
  const _StatBox({
    required this.value,
    required this.label,
    required this.valueColor,
    required this.bgIcon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -10,
            bottom: -15,
            child: Icon(bgIcon, size: 60, color: AppColors.subtleBg),
          ),
          Column(
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: valueColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
