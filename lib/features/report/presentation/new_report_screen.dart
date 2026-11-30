import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/connectivity_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../camera/domain/captured_photo.dart';
import '../../home/presentation/home_providers.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../profile/presentation/settings_providers.dart';
import '../domain/pollution_report.dart';
import '../domain/report_models.dart';
import '../widgets/anonymous_toggle_card.dart';
import '../widgets/category_selector.dart';
import '../widgets/offline_warning_banner.dart';
import '../widgets/photo_preview_card.dart';
import '../widgets/report_success_dialog.dart';
import 'report_providers.dart';

class NewReportScreen extends ConsumerStatefulWidget {
  final CapturedPhoto? photo;
  final VoidCallback? onRetake;
  final VoidCallback? onReportSubmitted;

  const NewReportScreen({
    super.key,
    this.photo,
    this.onRetake,
    this.onReportSubmitted,
  });

  @override
  ConsumerState<NewReportScreen> createState() => _NewReportScreenState();
}

class _NewReportScreenState extends ConsumerState<NewReportScreen> {
  ReportCategory _selectedCategory = ReportCategory.queimada;
  bool _manualAnonymous = true;
  bool _didToggleAnonymous = false;
  bool _isSubmitting = false;

  /// GPS da foto; sem ele, a última posição conhecida da Home.
  ({double latitude, double longitude})? _reportLocation() {
    final photo = widget.photo;
    if (photo != null && photo.hasLocation) {
      return (latitude: photo.latitude!, longitude: photo.longitude!);
    }
    final home = ref.read(homeLocationProvider).asData?.value;
    if (home == null) return null;
    return (latitude: home.latitude, longitude: home.longitude);
  }

  Future<Uint8List?> _readPhotoBytes(CapturedPhoto photo) => ref
      .read(reportMediaRepositoryProvider)
      .readCapturedBytes(photo.file.path, photo.file.readAsBytes);

  Future<void> _handleSubmit() async {
    if (_isSubmitting) return;
    final location = _reportLocation();
    if (location == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text(
            'Não foi possível obter sua localização. Ative o GPS e tente de novo.',
          ),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      Uint8List? preparedPhotoBytes;
      var exifRemoved = false;
      final photo = widget.photo;
      if (photo != null) {
        final rawBytes = await _readPhotoBytes(photo);
        if (rawBytes != null && rawBytes.isNotEmpty) {
          final prepared = await ref
              .read(reportMediaRepositoryProvider)
              .preparePhoto(rawBytes);
          preparedPhotoBytes = prepared.bytes;
          exifRemoved = prepared.exifRemoved;
        }
      }

      final online = ref.read(isOnlineProvider).asData?.value ?? false;
      final wifi = ref.read(isWifiProvider).asData?.value ?? false;

      // A denúncia é sempre anônima no Firestore: o switch não envia nome
      // nem UID (escopo, seção 5.1).
      final reportId = await ref
          .read(reportRepositoryProvider)
          .create(
            NewReportInput(
              category: _selectedCategory,
              createdAt: photo?.capturedAt ?? DateTime.now(),
              latitude: location.latitude,
              longitude: location.longitude,
              exifRemoved: exifRemoved,
            ),
          );

      if (preparedPhotoBytes != null) {
        if (online && wifi) {
          try {
            final photoUrl = await ref
                .read(reportMediaRepositoryProvider)
                .uploadPreparedPhoto(
                  reportId: reportId,
                  bytes: preparedPhotoBytes,
                )
                .timeout(const Duration(seconds: 12));
            await ref
                .read(reportRepositoryProvider)
                .attachPhoto(reportId: reportId, photoUrl: photoUrl);
          } catch (_) {
            await ref
                .read(pendingPhotoIdsProvider.notifier)
                .enqueue(reportId, preparedPhotoBytes);
          }
        } else {
          await ref
              .read(pendingPhotoIdsProvider.notifier)
              .enqueue(reportId, preparedPhotoBytes);
        }
      }

      await ref.read(confirmedReportsProvider.notifier).add(reportId);

      final gain = await ref
          .read(userProfileProvider.notifier)
          .registerReport();
      if (!mounted) return;

      await ReportSuccessDialog.show(context, gain: gain);
      if (!mounted) return;

      widget.onReportSubmitted?.call();
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOffline = ref.watch(isOnlineProvider).asData?.value == false;
    final isWifi = ref.watch(isWifiProvider).asData?.value ?? true;
    final anonymousDefault =
        ref.watch(appSettingsProvider).asData?.value.anonymousByDefault ?? true;
    final isAnonymous = _didToggleAnonymous
        ? _manualAnonymous
        : anonymousDefault;

    return Column(
      children: [
        isOffline ? const _OfflinePill() : const _LocationAttachedPill(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 120),
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Nova Denúncia',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMain,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Revise a foto e envie para a rede.',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 20),
                if (isOffline) ...[
                  const OfflineWarningBanner(),
                  const SizedBox(height: 16),
                ] else if (widget.photo != null && !isWifi) ...[
                  const _WifiQueueNoticeBanner(),
                  const SizedBox(height: 16),
                ],
                PhotoPreviewCard(
                  photo: widget.photo,
                  onRetake: () => widget.onRetake?.call(),
                ),
                const SizedBox(height: 22),
                CategorySelector(
                  selectedCategory: _selectedCategory,
                  onSelected: (category) =>
                      setState(() => _selectedCategory = category),
                ),
                const SizedBox(height: 20),
                AnonymousToggleCard(
                  isAnonymous: isAnonymous,
                  onChanged: (value) => setState(() {
                    _didToggleAnonymous = true;
                    _manualAnonymous = value;
                  }),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                    onPressed: _isSubmitting ? null : _handleSubmit,
                    icon: const Icon(Icons.send_outlined, size: 18),
                    label: const Text(
                      'Enviar para a Comunidade',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.textMain,
                      foregroundColor: Colors.white,
                      elevation: 4,
                      shadowColor: const Color(0x330F172A),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _OfflinePill extends StatelessWidget {
  const _OfflinePill();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(24),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 14, color: AppColors.warning),
            SizedBox(width: 6),
            Flexible(
              child: Text(
                'Offline',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocationAttachedPill extends StatelessWidget {
  const _LocationAttachedPill();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(24),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.location_on_outlined,
              size: 14,
              color: Color(0xFF10B981),
            ),
            SizedBox(width: 6),
            Flexible(
              child: Text(
                'Localização Anexada',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WifiQueueNoticeBanner extends StatelessWidget {
  const _WifiQueueNoticeBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.wifi_off_outlined, size: 20, color: Color(0xFF1D4ED8)),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Sem Wi-Fi no momento. A foto comprimida (sem EXIF) será enviada automaticamente quando houver Wi-Fi.',
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1E3A8A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
