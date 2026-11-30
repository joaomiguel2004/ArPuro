import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../report/domain/report_models.dart';
import '../../report/presentation/report_providers.dart';

class ReportDetailSheet extends ConsumerWidget {
  final MapReport report;

  const ReportDetailSheet({super.key, required this.report});

  static void show(BuildContext context, MapReport report) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ReportDetailSheet(report: report),
    );
  }

  Future<void> _confirm(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    await ref.read(reportRepositoryProvider).confirm(report.id);
    await ref.read(confirmedReportsProvider.notifier).add(report.id);
    messenger?.showSnackBar(
      const SnackBar(content: Text('Obrigado! Sua confirmação foi registrada.')),
    );
  }

  Future<void> _resolve(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    await ref.read(reportRepositoryProvider).markResolved(report.id);
    messenger?.showSnackBar(
      const SnackBar(content: Text('Foco marcado como resolvido.')),
    );
  }

  static ButtonStyle _actionStyle(Color color) => OutlinedButton.styleFrom(
    foregroundColor: color,
    side: BorderSide(color: color.withValues(alpha: 0.4)),
    padding: const EdgeInsets.symmetric(vertical: 12),
    textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = report.category.markerColor;
    final alreadyConfirmed =
        ref.watch(confirmedReportsProvider).asData?.value.contains(report.id) ??
        false;
    final isPendingPhoto =
        ref.watch(pendingPhotoIdsProvider).asData?.value.contains(report.id) ??
        false;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.surfaceBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F0F172A),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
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
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(report.category.icon, color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.category.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      report.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMain,
                      ),
                    ),
                  ],
                ),
              ),
              if (report.reportCount > 1)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.textMain,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${report.reportCount} relatos',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.subtleBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Wrap(
              spacing: 16,
              runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              children: [
                _MetaItem(
                  icon: Icons.location_on_outlined,
                  label: 'Região',
                  value: report.neighborhood,
                ),
                _MetaItem(
                  icon: Icons.near_me_outlined,
                  label: 'Distância',
                  value: report.distanceText,
                ),
                _MetaItem(
                  icon: Icons.access_time,
                  label: 'Registro',
                  value: report.timeLabel,
                ),
              ],
            ),
          ),
          if (report.photoUrl != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(
                report.photoUrl!,
                height: 140,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  height: 80,
                  color: AppColors.subtleBg,
                  alignment: Alignment.center,
                  child: const Text(
                    'Não foi possível carregar a foto.',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ),
              ),
            ),
            if (report.exifRemoved) ...[
              const SizedBox(height: 6),
              const Row(
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    size: 13,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 5),
                  Text(
                    'Foto comprimida · Metadados EXIF removidos',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ] else if (isPendingPhoto) ...[
            const SizedBox(height: 12),
            const Row(
              children: [
                Icon(
                  Icons.wifi_find_outlined,
                  size: 14,
                  color: AppColors.primary,
                ),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Foto salva no aparelho. Aguardando Wi-Fi para envio.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (report.isPendingSync) ...[
            const SizedBox(height: 12),
            const Row(
              children: [
                Icon(
                  Icons.cloud_upload_outlined,
                  size: 14,
                  color: AppColors.warning,
                ),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Salva no aparelho. Será enviada quando houver conexão.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final confirmBtn = OutlinedButton.icon(
                onPressed: alreadyConfirmed
                    ? null
                    : () => _confirm(context, ref),
                icon: Icon(
                  alreadyConfirmed ? Icons.check : Icons.visibility_outlined,
                  size: 16,
                ),
                label: Text(
                  alreadyConfirmed ? 'Confirmado' : 'Eu também vi isso',
                ),
                style: _actionStyle(AppColors.primary),
              );
              final resolveBtn = OutlinedButton.icon(
                onPressed: () => _resolve(context, ref),
                icon: const Icon(Icons.task_alt, size: 16),
                label: const Text('Foi resolvido'),
                style: _actionStyle(AppColors.textMain),
              );

              if (constraints.maxWidth < 320) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    confirmBtn,
                    const SizedBox(height: 8),
                    resolveBtn,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: confirmBtn),
                  const SizedBox(width: 10),
                  Expanded(child: resolveBtn),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.textMain,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 0,
              ),
              child: const Text(
                'Fechar',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          ],
        ),
      ),
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _MetaItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: AppColors.textMuted),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.textMain,
          ),
        ),
      ],
    );
  }
}
