import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../home/domain/air_quality.dart';
import '../../home/presentation/home_providers.dart';
import '../domain/app_settings.dart';
import '../presentation/settings_providers.dart';

class SettingsCard extends ConsumerWidget {
  const SettingsCard({super.key});

  Future<void> _toggleNotifications(WidgetRef ref, bool enabled) async {
    await ref
        .read(appSettingsProvider.notifier)
        .setNotificationsEnabled(enabled);
    if (enabled) {
      await ref.read(riskAlertServiceProvider).requestPermission();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(appSettingsProvider).asData?.value ?? const AppSettings();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            'PRIVACIDADE E ALERTAS',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textMain,
              letterSpacing: 0.5,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.surfaceBorder),
          ),
          child: Column(
            children: [
              _SettingRow(
                title: 'Notificações de Risco',
                subtitle: 'Alertas em picos de poluição',
                value: settings.notificationsEnabled,
                onChanged: (value) => _toggleNotifications(ref, value),
                showDivider: !settings.notificationsEnabled,
              ),
              if (settings.notificationsEnabled)
                _AlertLevelRow(
                  selected: settings.alertMinRisk,
                  onSelected: (risk) => ref
                      .read(appSettingsProvider.notifier)
                      .setAlertMinRisk(risk),
                ),
              const _AnonymousGuaranteeRow(),
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool showDivider;
  const _SettingRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    required this.showDivider,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: showDivider
            ? const Border(
                bottom: BorderSide(color: AppColors.subtleBg, width: 1),
              )
            : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMain,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeTrackColor: AppColors.primary,
            inactiveTrackColor: AppColors.surfaceBorder,
            thumbColor: WidgetStateProperty.all(Colors.white),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }
}

/// Alertas personalizados: o usuário escolhe a partir de qual risco
/// respiratório quer ser avisado quando o ar piorar.
class _AlertLevelRow extends StatelessWidget {
  final RespiratoryRisk selected;
  final ValueChanged<RespiratoryRisk> onSelected;

  const _AlertLevelRow({required this.selected, required this.onSelected});

  static const _options = [
    RespiratoryRisk.moderate,
    RespiratoryRisk.high,
    RespiratoryRisk.critical,
  ];

  String get _hint => switch (selected) {
    RespiratoryRisk.low || RespiratoryRisk.moderate =>
      'Mais avisos: indicado para asma, bronquite, crianças e idosos.',
    RespiratoryRisk.high => 'Equilíbrio entre proteção e poucos avisos.',
    RespiratoryRisk.critical => 'Só avisa nos picos mais graves de poluição.',
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(bottom: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.subtleBg, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Avisar quando o risco chegar a',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final risk in _options)
                ChoiceChip(
                  label: Text(risk.label),
                  selected: risk == selected,
                  showCheckmark: false,
                  selectedColor: Color(risk.colorValue),
                  backgroundColor: AppColors.surface,
                  side: BorderSide(
                    color: risk == selected
                        ? Color(risk.colorValue)
                        : AppColors.surfaceBorder,
                  ),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: risk == selected ? Colors.white : AppColors.textMain,
                  ),
                  onSelected: (_) => onSelected(risk),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _hint,
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _AnonymousGuaranteeRow extends StatelessWidget {
  const _AnonymousGuaranteeRow();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Anonimato Sempre Ativo',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMain,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Envio sem conta pessoal · EXIF e dados pessoais removidos',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.greenBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Ativo',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
