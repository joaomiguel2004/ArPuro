import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../home/presentation/home_providers.dart';
import '../domain/region_comparison.dart';
import 'favorites_providers.dart';
import 'region_comparison_providers.dart';

/// Comparação da qualidade do ar entre a localização atual e os locais
/// favoritos (Aditivo Unidade II), aberta pelo card de favoritos do Perfil.
class RegionComparisonScreen extends ConsumerWidget {
  const RegionComparisonScreen({super.key});

  RegionReading _resolve(
    WidgetRef ref, {
    required String id,
    required String name,
    required RegionQuery? query,
    bool isCurrentLocation = false,
    bool locationFailed = false,
  }) {
    if (query == null) {
      return RegionReading(
        id: id,
        name: name,
        isCurrentLocation: isCurrentLocation,
        failed: locationFailed,
      );
    }
    final async = ref.watch(regionAirQualityProvider(query));
    return RegionReading(
      id: id,
      name: name,
      isCurrentLocation: isCurrentLocation,
      reading: async.asData?.value,
      failed: async.hasError,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites =
        ref.watch(favoritePlacesProvider).asData?.value ?? const [];
    final gpsAsync = ref.watch(homeLocationProvider);
    final gps = gpsAsync.asData?.value;

    final regions = [
      _resolve(
        ref,
        id: 'gps',
        name: 'Sua localização',
        isCurrentLocation: true,
        query: gps == null
            ? null
            : (
                latitude: gps.latitude,
                longitude: gps.longitude,
                label: 'Sua localização',
              ),
        locationFailed: gpsAsync.hasError,
      ),
      for (final place in favorites)
        _resolve(
          ref,
          id: place.id,
          name: place.name,
          query: (
            latitude: place.latitude,
            longitude: place.longitude,
            label: place.name,
          ),
        ),
    ];
    final comparison = RegionComparison(regions);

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
                      'Comparar regiões',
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
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Qualidade do ar agora (IQAr), do ar mais limpo para o mais poluído.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (comparison.best != null) ...[
                      _ComparisonSummary(comparison: comparison),
                      const SizedBox(height: 16),
                    ],
                    for (var i = 0; i < comparison.ranked.length; i++) ...[
                      _RegionTile(
                        position: comparison.ranked[i].reading == null
                            ? null
                            : i + 1,
                        region: comparison.ranked[i],
                        scaleMax: comparison.scaleMax,
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (favorites.isEmpty)
                      const Text(
                        'Salve bairros ou cidades como favoritos no Mapa para compará-los com a sua localização.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: AppColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComparisonSummary extends StatelessWidget {
  final RegionComparison comparison;

  const _ComparisonSummary({required this.comparison});

  @override
  Widget build(BuildContext context) {
    final best = comparison.best!;
    final worst = comparison.worst!;
    final spread = comparison.spread;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.greenBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.eco_outlined, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              spread == 0
                  ? 'Todas as regiões estão com o mesmo índice agora.'
                  : 'Melhor ar agora: ${best.name}. '
                        'O IQAr em ${worst.name} está $spread pontos acima.',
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

class _RegionTile extends StatelessWidget {
  final int? position;
  final RegionReading region;
  final int scaleMax;

  const _RegionTile({
    required this.position,
    required this.region,
    required this.scaleMax,
  });

  @override
  Widget build(BuildContext context) {
    final reading = region.reading;
    final color = reading == null
        ? AppColors.textLight
        : Color(reading.band.colorValue);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                region.isCurrentLocation
                    ? Icons.my_location
                    : Icons.place_outlined,
                size: 18,
                color: AppColors.textMuted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  position == null ? region.name : '$positionº  ${region.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMain,
                  ),
                ),
              ),
              if (reading != null)
                Text(
                  '${reading.index}',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                )
              else if (region.isLoading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (reading != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (reading.index / scaleMax).clamp(0.02, 1.0),
                minHeight: 8,
                backgroundColor: AppColors.subtleBg,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _Chip(text: 'Ar ${reading.band.label}', color: color),
                _Chip(
                  text: 'Risco ${reading.risk.label}',
                  color: Color(reading.risk.colorValue),
                ),
                _Chip(
                  text: reading.dominantPollutant,
                  color: AppColors.textMuted,
                ),
                if (reading.isStale)
                  const _Chip(text: 'Desatualizado', color: AppColors.warning),
              ],
            ),
          ] else
            Text(
              region.failed
                  ? 'Sem dados agora. Verifique a conexão e tente de novo.'
                  : 'Consultando a qualidade do ar...',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  final Color color;

  const _Chip({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
