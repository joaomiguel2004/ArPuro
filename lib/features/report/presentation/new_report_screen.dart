import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/anonymous_auth_service.dart';
import '../../../core/network/connectivity_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../camera/domain/captured_photo.dart';
import '../../home/presentation/home_providers.dart';
import '../../profile/presentation/profile_providers.dart';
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

  Future<Uint8List?> _readPhotoBytes(CapturedPhoto photo) {
    final reader = photo.readBytes;
    if (reader == null) return Future.value(null);
    return ref
        .read(reportMediaRepositoryProvider)
        .readCapturedBytes(photo.path, reader);
  }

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

      final createdAt = photo?.capturedAt ?? DateTime.now();
      final online = ref.read(isOnlineProvider).asData?.value ?? false;
      final wifi = ref.read(isWifiProvider).asData?.value ?? false;
      final reportRepo = ref.read(reportRepositoryProvider);

      late final String reportId;
      var queuedForWifi = false;

      if (online && wifi) {
        final uid = await ref.read(anonymousAuthServiceProvider).ensureSignedIn();
        if (uid != null) {
          try {
            reportId = await reportRepo.create(
              NewReportInput(
                category: _selectedCategory,
                createdAt: createdAt,
                latitude: location.latitude,
                longitude: location.longitude,
                exifRemoved: exifRemoved,
              ),
              awaitServerCommit: true,
            );
          } catch (_) {
            reportId = await _enqueueFullDraft(
              reportRepo: reportRepo,
              createdAt: createdAt,
              latitude: location.latitude,
              longitude: location.longitude,
              hasPhoto: preparedPhotoBytes != null,
              exifRemoved: exifRemoved,
            );
            queuedForWifi = true;
          }
        } else {
          reportId = await _enqueueFullDraft(
            reportRepo: reportRepo,
            createdAt: createdAt,
            latitude: location.latitude,
            longitude: location.longitude,
            hasPhoto: preparedPhotoBytes != null,
            exifRemoved: exifRemoved,
          );
          queuedForWifi = true;
        }
      } else {
        // RNF04: fora do Wi-Fi (offline ou dados móveis), toda a denúncia
        // aguarda Wi-Fi e sessão autenticada antes de sair do aparelho.
        reportId = await _enqueueFullDraft(
          reportRepo: reportRepo,
          createdAt: createdAt,
          latitude: location.latitude,
          longitude: location.longitude,
          hasPhoto: preparedPhotoBytes != null,
          exifRemoved: exifRemoved,
        );
        queuedForWifi = true;
      }

      if (preparedPhotoBytes != null) {
        await ref
            .read(pendingPhotoIdsProvider.notifier)
            .enqueue(reportId, preparedPhotoBytes);
      }

      await ref.read(confirmedReportsProvider.notifier).add(reportId);

      final gain = await ref
          .read(userProfileProvider.notifier)
          .registerReport(reportId: reportId);
      if (!mounted) return;

      await ReportSuccessDialog.show(
        context,
        gain: gain,
        isQueuedForWifi: queuedForWifi,
      );
      if (!mounted) return;

      widget.onReportSubmitted?.call();
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<String> _enqueueFullDraft({
    required dynamic reportRepo,
    required DateTime createdAt,
    required double latitude,
    required double longitude,
    required bool hasPhoto,
    required bool exifRemoved,
  }) async {
    final draftId = ref.read(reportRepositoryProvider).allocateId();
    await ref
        .read(pendingReportsProvider.notifier)
        .enqueue(
          QueuedReportDraft(
            id: draftId,
            category: _selectedCategory,
            createdAt: createdAt,
            latitude: latitude,
            longitude: longitude,
            hasPhoto: hasPhoto,
            exifRemoved: exifRemoved,
          ),
        );
    return draftId;
  }

  @override
  Widget build(BuildContext context) {
    final isOffline = ref.watch(isOnlineProvider).asData?.value == false;
    final isWifi = ref.watch(isWifiProvider).asData?.value ?? true;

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
                ] else if (!isWifi) ...[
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
                const AnonymousNoticeCard(),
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
              'Sem Wi-Fi no momento. A denúncia completa e a foto comprimida (sem EXIF) serão enviadas automaticamente quando houver Wi-Fi.',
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
