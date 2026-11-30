import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../home/presentation/home_providers.dart';
import '../../profile/domain/app_settings.dart';
import '../../profile/presentation/settings_providers.dart';
import '../domain/seasonal_forecast.dart';
import '../presentation/health_providers.dart';

class SeasonalForecastSheet extends ConsumerWidget {
  const SeasonalForecastSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const SeasonalForecastSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final forecastState = ref.watch(seasonalForecastProvider);
    final settings =
        ref.watch(appSettingsProvider).asData?.value ?? const AppSettings();
    final buttonLabel = settings.healthGroups.contains(HealthGroup.asthmatic)
        ? 'Entendi, preparar inalador'
        : 'Entendi, acompanhar alertas';

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD1D5DB),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _SheetHeader(
                  subtitle: forecastState.when(
                    data: (data) => '${data.locationLabel} • Próximos 4 meses',
                    loading: () => 'Consultando histórico regional...',
                    error: (_, _) => 'Histórico sazonal indisponível',
                  ),
                  isStale: forecastState.asData?.value.isStale ?? false,
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: SingleChildScrollView(
                    child: forecastState.when(
                      data: (forecast) => _ForecastContent(forecast: forecast),
                      loading: () => const _LoadingState(),
                      error: (_, _) => _ErrorState(
                        onRetry: () {
                          ref.invalidate(homeLocationProvider);
                          ref.invalidate(seasonalForecastProvider);
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.textMain,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      buttonLabel,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetHeader extends StatelessWidget {
  final String subtitle;
  final bool isStale;

  const _SheetHeader({required this.subtitle, required this.isStale});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.subtleBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.calendar_today_outlined,
            size: 20,
            color: AppColors.textMain,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Flexible(
                    child: Text(
                      'Previsão Sazonal',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMain,
                      ),
                    ),
                  ),
                  if (isStale) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Em cache',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF9A3412),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ForecastContent extends StatelessWidget {
  final SeasonalForecast forecast;

  const _ForecastContent({required this.forecast});

  @override
  Widget build(BuildContext context) {
    final peakMonth = forecast.peakMonth.month;
    final palette = _alertPalette(forecast);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.surfaceBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (final item in forecast.months)
                _MonthBar(
                  label: item.shortLabel,
                  iqarValue: item.peakIqar,
                  fireCount: item.communityFireReports,
                  fill: item.relativeFill,
                  color: Color(item.band.colorValue),
                  highlightLabel: item.month == peakMonth,
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              color: palette.background,
              border: Border(
                left: BorderSide(color: palette.accent, width: 4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  forecast.alertTitle,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: palette.title,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  forecast.alertDescription,
                  style: TextStyle(
                    fontSize: 13,
                    color: palette.body,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Fonte: ${forecast.sourceLabel}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: palette.body.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static ({Color background, Color accent, Color title, Color body})
  _alertPalette(SeasonalForecast forecast) {
    if (forecast.isCriticalPeak) {
      return (
        background: const Color(0xFFFEF2F2),
        accent: AppColors.danger,
        title: const Color(0xFFDC2626),
        body: const Color(0xFF991B1B),
      );
    }
    if (forecast.isModeratePeak) {
      return (
        background: const Color(0xFFFFFBEB),
        accent: AppColors.warning,
        title: const Color(0xFFB45309),
        body: const Color(0xFF92400E),
      );
    }
    return (
      background: const Color(0xFFECFDF5),
      accent: AppColors.primary,
      title: const Color(0xFF047857),
      body: const Color(0xFF065F46),
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: const Column(
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 14),
          Text(
            'Analisando série histórica de poluentes da sua região...',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final VoidCallback onRetry;

  const _ErrorState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.subtleBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 32,
            color: AppColors.textMuted,
          ),
          const SizedBox(height: 10),
          const Text(
            'Não foi possível carregar o histórico sazonal sem conexão.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textMain,
            ),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Tentar novamente'),
          ),
        ],
      ),
    );
  }
}

class _MonthBar extends StatelessWidget {
  final String label;
  final int iqarValue;
  final int fireCount;
  final double fill;
  final Color color;
  final bool highlightLabel;

  const _MonthBar({
    required this.label,
    required this.iqarValue,
    required this.fireCount,
    required this.fill,
    required this.color,
    required this.highlightLabel,
  });

  @override
  Widget build(BuildContext context) {
    const double barHeight = 92;
    const double barWidth = 24;

    return Semantics(
      label: '$label: pico histórico de IQAr $iqarValue',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$iqarValue',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: highlightLabel ? color : AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: barWidth,
            height: barHeight,
            decoration: BoxDecoration(
              color: AppColors.subtleBg,
              borderRadius: BorderRadius.circular(6),
            ),
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              heightFactor: fill.clamp(0.0, 1.0),
              widthFactor: 1.0,
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: highlightLabel ? FontWeight.w700 : FontWeight.w600,
              color: highlightLabel ? color : AppColors.textMuted,
            ),
          ),
          if (fireCount > 0) ...[
            const SizedBox(height: 2),
            Text(
              '🔥$fireCount',
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
