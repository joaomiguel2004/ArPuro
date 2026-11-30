import 'dart:convert';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/exif_sanitizer.dart';
import '../domain/report_media.dart';
import '../domain/report_media_repository.dart';
import 'local_photo_store.dart';

typedef PhotoCompressor = Future<Uint8List> Function(Uint8List rawBytes);

/// Comprime imagens, remove metadados EXIF/IPTC/comentários (RNF02) e mantém
/// a fila offline sincronizada somente em Wi-Fi com Firebase Storage (RNF04).
class FirebaseReportMediaRepository implements ReportMediaRepository {
  static const _queueKey = 'pending_photo_uploads_v1';
  static const _storageFolder = 'denuncias_focos';

  final FirebaseStorage? storage;
  final LocalPhotoStore _store;
  final PhotoCompressor? compress;
  final DateTime Function() _now;

  FirebaseReportMediaRepository({
    this.storage,
    LocalPhotoStore? store,
    this.compress,
    DateTime Function()? now,
  }) : _store = store ?? createLocalPhotoStore(),
       _now = now ?? DateTime.now;

  FirebaseStorage get _firebaseStorage => storage ?? FirebaseStorage.instance;

  @override
  Future<Uint8List?> readCapturedBytes(
    String path,
    Future<Uint8List> Function() read,
  ) async {
    try {
      return await read();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<PreparedReportMedia> preparePhoto(Uint8List rawBytes) async {
    final compressed = await _compressPhoto(rawBytes);
    var sanitized = stripImageMetadata(compressed);
    if (hasMetadataSegments(sanitized)) {
      sanitized = stripImageMetadata(sanitized);
    }
    return PreparedReportMedia(
      bytes: sanitized,
      exifRemoved: !hasMetadataSegments(sanitized),
    );
  }

  Future<Uint8List> _compressPhoto(Uint8List rawBytes) async {
    if (rawBytes.isEmpty) return rawBytes;
    final customCompressor = compress;
    if (customCompressor != null) {
      return customCompressor(rawBytes);
    }

    try {
      final result = await FlutterImageCompress.compressWithList(
        rawBytes,
        minWidth: 1280,
        minHeight: 1280,
        quality: 75,
        format: CompressFormat.jpeg,
        keepExif: false,
      );
      return result.isEmpty ? rawBytes : result;
    } on MissingPluginException {
      return rawBytes;
    } on UnimplementedError {
      return rawBytes;
    } on UnsupportedError {
      return rawBytes;
    } on PlatformException {
      return rawBytes;
    }
  }

  @override
  Future<String> uploadPreparedPhoto({
    required String reportId,
    required Uint8List bytes,
  }) async {
    final sanitized = stripImageMetadata(bytes);
    final ref = _firebaseStorage.ref('$_storageFolder/$reportId.jpg');
    await ref.putData(
      sanitized,
      SettableMetadata(contentType: 'image/jpeg'),
    );
    return ref.getDownloadURL();
  }

  @override
  Future<void> enqueuePendingPhoto({
    required String reportId,
    required Uint8List bytes,
  }) async {
    final sanitized = stripImageMetadata(bytes);
    await _store.write(reportId, sanitized);

    final current = await loadPendingUploads();
    final filtered = current.where((item) => item.reportId != reportId).toList()
      ..add(PendingPhotoUpload(reportId: reportId, queuedAt: _now()));
    await _saveQueue(filtered);
  }

  @override
  Future<List<PendingPhotoUpload>> loadPendingUploads() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_queueKey);
    if (raw == null || raw.isEmpty) return const [];

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return [
        for (final entry in decoded)
          if (entry is Map<String, dynamic> &&
              entry['reportId'] is String &&
              entry['queuedAt'] is String)
            PendingPhotoUpload(
              reportId: entry['reportId'] as String,
              queuedAt:
                  DateTime.tryParse(entry['queuedAt'] as String) ?? _now(),
            ),
      ];
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<List<String>> syncPendingUploads({
    required bool Function() canContinue,
    required Future<void> Function(String reportId, String photoUrl) onUploaded,
  }) async {
    final pending = await loadPendingUploads();
    if (pending.isEmpty) return const [];

    final remaining = <PendingPhotoUpload>[];
    final uploadedIds = <String>[];

    for (var i = 0; i < pending.length; i++) {
      final item = pending[i];
      if (!canContinue()) {
        remaining.addAll(pending.sublist(i));
        break;
      }

      final bytes = await _store.read(item.reportId);
      if (bytes == null || bytes.isEmpty) {
        await _store.delete(item.reportId);
        continue;
      }

      try {
        final photoUrl = await uploadPreparedPhoto(
          reportId: item.reportId,
          bytes: bytes,
        );
        await onUploaded(item.reportId, photoUrl);
        await _store.delete(item.reportId);
        uploadedIds.add(item.reportId);
      } catch (_) {
        remaining.add(item);
      }
    }

    await _saveQueue(remaining);
    return uploadedIds;
  }

  Future<void> _saveQueue(List<PendingPhotoUpload> items) async {
    final preferences = await SharedPreferences.getInstance();
    if (items.isEmpty) {
      await preferences.remove(_queueKey);
      return;
    }
    final payload = [
      for (final item in items)
        {
          'reportId': item.reportId,
          'queuedAt': item.queuedAt.toIso8601String(),
        },
    ];
    await preferences.setString(_queueKey, jsonEncode(payload));
  }
}
