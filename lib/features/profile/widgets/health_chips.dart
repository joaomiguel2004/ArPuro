import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/app_settings.dart';
import '../presentation/settings_providers.dart';

class HealthChips extends ConsumerWidget {
  const HealthChips({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(appSettingsProvider).asData?.value ?? const AppSettings();
    final chips = [
      (HealthGroup.asthmatic, Icons.show_chart),
      (HealthGroup.children, Icons.sentiment_satisfied_alt),
      (HealthGroup.elderly, Icons.people_outline),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'MEU PERFIL DE SAÚDE',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMain,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Para alertas precisos',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted.withValues(alpha: 0.8),
                  ),
                ),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: List.generate(chips.length, (i) {
              final (group, icon) = chips[i];
              final isActive = settings.healthGroups.contains(group);
              return Padding(
                padding: EdgeInsets.only(right: i < chips.length - 1 ? 8 : 0),
                child: GestureDetector(
                  onTap: () => ref
                      .read(appSettingsProvider.notifier)
                      .toggleHealthGroup(group),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isActive
                          ? const Color(0xFFEFF6FF)
                          : AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isActive
                            ? const Color(0xFF93C5FD)
                            : AppColors.surfaceBorder,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x05000000),
                          blurRadius: 4,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          icon,
                          size: 16,
                          color: isActive
                              ? const Color(0xFF1D4ED8)
                              : AppColors.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          group.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isActive
                                ? const Color(0xFF1D4ED8)
                                : AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}
