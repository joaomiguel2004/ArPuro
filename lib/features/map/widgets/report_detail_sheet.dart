import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../report/domain/pollution_report.dart';
import '../../report/domain/report_models.dart';
import '../../profile/domain/user_profile.dart';
import '../../profile/presentation/profile_providers.dart';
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
    await ref.read(userProfileProvider.notifier).registerValidation();
    messenger?.showSnackBar(
      const SnackBar(
        content: Text(
          'Obrigado! Sua confirmação foi registrada '
          '(+${UserProfile.xpPerValidation} XP).',
        ),
      ),
    );
  }

  Future<void> _resolve(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    final sent = await ref
        .read(resolutionVotesProvider.notifier)
        .vote(report.id);
    const limit = PollutionReport.resolutionVoteLimit;
    final votes = report.resolutionVotes + 1;
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          !sent
              ? 'Sem conexão com o servidor. Tente de novo mais tarde.'
              : votes >= limit
              ? 'Obrigado! Com seu voto, o foco foi marcado como resolvido.'
              : 'Obrigado! Seu voto foi registrado ($votes de $limit). '
                    'O foco sai do mapa quando $limit pessoas confirmarem '
                    'que foi resolvido.',
        ),
      ),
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
    final alreadyVotedResolved =
        ref.watch(resolutionVotesProvider).asData?.value.contains(report.id) ??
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
          if (report.photoUrl != null && report.isPhotoHidden) ...[
            const SizedBox(height: 12),
            const _HiddenPhotoNotice(),
          ] else if (report.photoUrl != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: _ReportPhoto(photoRef: report.photoUrl!),
            ),
            if (report.canFlagPhoto) _FlagPhotoButton(reportId: report.id),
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
                onPressed: alreadyVotedResolved
                    ? null
                    : () => _resolve(context, ref),
                icon: Icon(
                  alreadyVotedResolved ? Icons.check : Icons.task_alt,
                  size: 16,
                ),
                label: Text(
                  alreadyVotedResolved ? 'Voto registrado' : 'Foi resolvido',
                ),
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
          if (report.resolutionVotes > 0) ...[
            const SizedBox(height: 8),
            Text(
              '${report.resolutionVotes} de '
              '${PollutionReport.resolutionVoteLimit} pessoas disseram que '
              'já foi resolvido.',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
          ],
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

/// Foto da denúncia: baixada do Firestore só quando o detalhe é aberto e
/// decodificada no tamanho exibido, para poupar memória em aparelhos antigos.
///
/// Abre embaçada (moderação): a pessoa só vê o conteúdo se tocar.
class _ReportPhoto extends ConsumerStatefulWidget {
  final String photoRef;

  const _ReportPhoto({required this.photoRef});

  @override
  ConsumerState<_ReportPhoto> createState() => _ReportPhotoState();
}

class _ReportPhotoState extends ConsumerState<_ReportPhoto> {
  static const _height = 140.0;

  bool _revealed = false;

  Widget _message(String text) => Container(
    height: 80,
    width: double.infinity,
    color: AppColors.subtleBg,
    alignment: Alignment.center,
    child: Text(
      text,
      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
    ),
  );

  Widget _image(ImageProvider provider) {
    final image = Image(
      image: provider,
      height: _height,
      width: double.infinity,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => _message('Não foi possível carregar a foto.'),
    );
    if (_revealed) return image;
    return GestureDetector(
      onTap: () => setState(() => _revealed = true),
      child: Semantics(
        button: true,
        label: 'Foto embaçada. Toque para ver.',
        excludeSemantics: true,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: image,
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.visibility_outlined, size: 15, color: Colors.white),
                  SizedBox(width: 6),
                  Text(
                    'Toque para ver a foto',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cacheHeight = (_height * MediaQuery.devicePixelRatioOf(context))
        .round();
    final photoRef = widget.photoRef;
    // Denúncias antigas, do tempo do Firebase Storage, guardam uma URL.
    if (photoRef.startsWith('http')) {
      return _image(
        ResizeImage(NetworkImage(photoRef), height: cacheHeight),
      );
    }
    return ref
        .watch(reportPhotoProvider(photoRef))
        .when(
          loading: () => Container(
            height: _height,
            color: AppColors.subtleBg,
            alignment: Alignment.center,
            child: const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ),
          error: (_, _) => _message('Não foi possível carregar a foto.'),
          data: (bytes) => bytes == null
              ? _message('Foto indisponível.')
              : _image(ResizeImage(MemoryImage(bytes), height: cacheHeight)),
        );
  }
}

/// Aviso no lugar da foto ocultada pela moderação.
class _HiddenPhotoNotice extends StatelessWidget {
  const _HiddenPhotoNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.subtleBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        children: [
          Icon(Icons.hide_image_outlined, size: 20, color: AppColors.textMuted),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Foto ocultada após denúncias da comunidade. '
              'Ela passa por revisão da equipe ArPuro.',
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Denunciar foto imprópria" (moderação pela comunidade).
class _FlagPhotoButton extends ConsumerWidget {
  final String reportId;

  const _FlagPhotoButton({required this.reportId});

  Future<void> _flag(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Denunciar foto?'),
        content: const Text(
          'Use se a foto for imprópria (nudez, violência, rostos ou placas '
          'expostos, ou sem relação com poluição). Com '
          '${PollutionReport.photoFlagLimit} denúncias ela é ocultada para '
          'todos até a revisão da equipe.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Denunciar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final sent = await ref.read(flaggedPhotosProvider.notifier).flag(reportId);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          sent
              ? 'Obrigado! A foto foi denunciada para revisão.'
              : 'Sem conexão com o servidor. Tente de novo mais tarde.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alreadyFlagged =
        ref.watch(flaggedPhotosProvider).asData?.value.contains(reportId) ??
        false;
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: alreadyFlagged ? null : () => _flag(context, ref),
        style: TextButton.styleFrom(
          foregroundColor: const Color(0xFFDC2626),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
        icon: const Icon(Icons.flag_outlined, size: 16),
        label: Text(
          alreadyFlagged ? 'Você denunciou esta foto' : 'Denunciar foto imprópria',
        ),
      ),
    );
  }
}
