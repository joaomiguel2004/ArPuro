import 'dart:convert';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/exif_sanitizer.dart';
import '../domain/report_media.dart';
import '../domain/report_media_repository.dart';
import 'local_photo_store.dart';

typedef PhotoCompressor = Future<Uint8List> Function(Uint8List rawBytes);

/// Comprime imagens, remove metadados EXIF/IPTC/comentários (RNF02) e mantém
/// a fila offline sincronizada somente em Wi-Fi com Cloud Firestore (RNF04).
class FirebaseReportMediaRepository implements ReportMediaRepository {
  static const _queueKey = 'pending_photo_uploads_v1';
  static const photoCollection = 'fotos_denuncias';

  /// Teto da foto: o documento do Firestore aceita até 1 MiB no total.
  static const maxPhotoBytes = 700 * 1024;

  /// Tentativas de compressão, da melhor para a mais leve, até caber em
  /// [maxPhotoBytes].
  static const _compressionSteps = [
    (side: 1280, quality: 75),
    (side: 960, quality: 65),
    (side: 720, quality: 55),
  ];

  final FirebaseFirestore? firestore;
  final LocalPhotoStore _store;
  Future<void> _queueLock = Future.value();
  final PhotoCompressor? compress;
  final DateTime Function() _now;

  FirebaseReportMediaRepository({
    this.firestore,
    LocalPhotoStore? store,
    this.compress,
    DateTime Function()? now,
  }) : _store = store ?? createLocalPhotoStore(),
       _now = now ?? DateTime.now;

  CollectionReference<Map<String, dynamic>> get _photos =>
      (firestore ?? FirebaseFirestore.instance).collection(photoCollection);

  static String photoRefFor(String reportId) => '$photoCollection/$reportId';

  static bool isFirestorePhotoRef(String value) =>
      value.startsWith('$photoCollection/');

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
    final mime = detectImageMimeType(sanitized);
    final isClean =
        mime != null && !hasMetadataSegments(sanitized);
    return PreparedReportMedia(
      bytes: sanitized,
      exifRemoved: isClean,
      mimeType: mime ?? 'application/octet-stream',
    );
  }

  Future<Uint8List> _compressPhoto(Uint8List rawBytes) async {
    if (rawBytes.isEmpty) return rawBytes;
    final customCompressor = compress;
    if (customCompressor != null) {
      return customCompressor(rawBytes);
    }

    var best = rawBytes;
    var pluginSupported = true;
    for (final step in _compressionSteps) {
      final outcome = await _compressOnce(rawBytes, step.side, step.quality);
      pluginSupported = outcome.supported;
      if (!pluginSupported) break;
      final result = outcome.bytes;
      if (result.isNotEmpty && result.length < best.length) best = result;
      if (best.length <= maxPhotoBytes) break;
    }

    // Fallback nativo (ex.: Web ou formato não recomprimido pelo plugin):
    // reamostra via dart:ui para descartar EXIF e tentar caber em maxPhotoBytes.
    if (!pluginSupported ||
        best.length > maxPhotoBytes ||
        !isSupportedSanitizableImage(best)) {
      final resampled = await _resampleViaUi(best);
      if (resampled != null &&
          (resampled.length < best.length ||
              !isSupportedSanitizableImage(best))) {
        best = resampled;
      }
    }
    return best;
  }

  Future<({Uint8List bytes, bool supported})> _compressOnce(
    Uint8List rawBytes,
    int side,
    int quality,
  ) async {
    try {
      final result = await FlutterImageCompress.compressWithList(
        rawBytes,
        minWidth: side,
        minHeight: side,
        quality: quality,
        format: CompressFormat.jpeg,
        keepExif: false,
      );
      return (bytes: result, supported: true);
    } on MissingPluginException {
      return (bytes: rawBytes, supported: false);
    } on UnimplementedError {
      return (bytes: rawBytes, supported: false);
    } on UnsupportedError {
      return (bytes: rawBytes, supported: false);
    } on PlatformException {
      return (bytes: rawBytes, supported: false);
    }
  }

  Future<Uint8List?> _resampleViaUi(Uint8List rawBytes) async {
    for (final maxSide in const [1024, 720, 540]) {
      try {
        final codec = await ui.instantiateImageCodec(
          rawBytes,
          targetWidth: maxSide,
        );
        final frame = await codec.getNextFrame();
        final data = await frame.image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        frame.image.dispose();
        codec.dispose();
        if (data == null) continue;
        final encoded = data.buffer.asUint8List();
        if (encoded.length <= maxPhotoBytes) return encoded;
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  @override
  Future<String> uploadPreparedPhoto({
    required String reportId,
    required Uint8List bytes,
  }) async {
    final sanitized = stripImageMetadata(bytes);
    final mime = detectImageMimeType(sanitized);
    if (mime == null) {
      throw StateError(
        'Formato de imagem não suportado para remoção segura de EXIF.',
      );
    }
    if (sanitized.length > maxPhotoBytes) {
      throw StateError(
        'Foto com ${sanitized.length} bytes excede o limite de $maxPhotoBytes.',
      );
    }
    final doc = _photos.doc(reportId);
    final existing = await doc.get(const GetOptions(source: Source.server));
    if (!existing.exists) {
      await doc.set({
        'dados': Blob(sanitized),
        'tipo': mime,
        'tamanho': sanitized.length,
      });
    }
    return photoRefFor(reportId);
  }

  @override
  Future<Uint8List?> loadPhoto(String photoRef) async {
    if (!isFirestorePhotoRef(photoRef)) return null;
    final reportId = photoRef.substring(photoCollection.length + 1);
    final snapshot = await _photos.doc(reportId).get();
    final data = snapshot.data()?['dados'];
    return data is Blob ? data.bytes : null;
  }

  @override
  Future<void> enqueuePendingPhoto({
    required String reportId,
    required Uint8List bytes,
  }) async {
    final sanitized = stripImageMetadata(bytes);
    await _store.write(reportId, sanitized);
    await _updateQueue(
      (current) => [
        for (final item in current)
          if (item.reportId != reportId) item,
        PendingPhotoUpload(reportId: reportId, queuedAt: _now()),
      ],
    );
  }

  Future<void> _updateQueue(
    List<PendingPhotoUpload> Function(List<PendingPhotoUpload> current)
    change,
  ) {
    final next = _queueLock.then((_) async {
      await _saveQueue(change(await _readQueue()));
    });
    _queueLock = next.catchError((_) {});
    return next;
  }

  @override
  Future<List<PendingPhotoUpload>> loadPendingUploads() async {
    final queue = await _readQueue();
    final queuedIds = {for (final item in queue) item.reportId};
    List<String> storedIds;
    try {
      storedIds = await _store.listIds();
    } catch (_) {
      storedIds = const [];
    }
    final orphans = [
      for (final id in storedIds)
        if (!queuedIds.contains(id))
          PendingPhotoUpload(reportId: id, queuedAt: _now()),
    ];
    if (orphans.isEmpty) return queue;
    await _updateQueue(
      (current) => [
        ...current,
        for (final orphan in orphans)
          if (!current.any((item) => item.reportId == orphan.reportId)) orphan,
      ],
    );
    return [...queue, ...orphans];
  }

  Future<List<PendingPhotoUpload>> _readQueue() async {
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

    final uploadedIds = <String>[];
    final discardedIds = <String>[];

    for (final item in pending) {
      if (!canContinue()) break;

      final bytes = await _store.read(item.reportId);
      if (bytes == null || bytes.isEmpty) {
        await _store.delete(item.reportId);
        discardedIds.add(item.reportId);
        continue;
      }

      if (bytes.length > maxPhotoBytes || !isSupportedSanitizableImage(bytes)) {
        await _store.delete(item.reportId);
        discardedIds.add(item.reportId);
        continue;
      }

      try {
        final photoUrl = await uploadPreparedPhoto(
          reportId: item.reportId,
          bytes: bytes,
        ).timeout(const Duration(seconds: 30));
        await onUploaded(item.reportId, photoUrl);
        await _store.delete(item.reportId);
        uploadedIds.add(item.reportId);
      } catch (_) {
        // Permanece na fila para a próxima tentativa (ex.: denúncia pai ainda
        // não confirmada no servidor ou perda momentânea de conexão).
      }
    }

    final done = {...uploadedIds, ...discardedIds};
    if (done.isNotEmpty) {
      await _updateQueue(
        (current) => [
          for (final item in current)
            if (!done.contains(item.reportId)) item,
        ],
      );
    }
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
