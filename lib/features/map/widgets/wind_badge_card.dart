import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/wind.dart';

/// Selo do vento atual. A seta aponta para onde o vento sopra (para onde a
/// fumaça vai); o rótulo diz de onde ele vem, como na meteorologia.
class WindBadgeCard extends StatelessWidget {
  /// `null` enquanto carrega ou se a Open-Meteo estiver indisponível.
  final WindReading? wind;

  const WindBadgeCard({super.key, this.wind});

  static const _names = {
    'N': 'norte',
    'NE': 'nordeste',
    'L': 'leste',
    'SE': 'sudeste',
    'S': 'sul',
    'SO': 'sudoeste',
    'O': 'oeste',
    'NO': 'noroeste',
  };

  @override
  Widget build(BuildContext context) {
    final wind = this.wind;
    final speedText = wind == null
        ? '-- km/h'
        : '${wind.speedKmh.round()} km/h';
    final directionText = wind == null ? 'VENTO' : 'VENTO ${wind.fromLabel}';
    return Semantics(
      label: wind == null
          ? 'Vento indisponível'
          : 'Vento de ${_names[wind.fromLabel]} a ${wind.speedKmh.round()} '
                'quilômetros por hora',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.surfaceBorder),
          boxShadow: const [
            BoxShadow(
              color: Color(0x140F172A),
              blurRadius: 14,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: Color(0xFFEFF6FF),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Transform.rotate(
                  angle: (wind?.towardDegrees ?? 0) * math.pi / 180,
                  child: Icon(
                    wind == null ? Icons.air_rounded : Icons.navigation_rounded,
                    size: 18,
                    color: const Color(0xFF3B82F6),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              speedText,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.textMain,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              directionText,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
