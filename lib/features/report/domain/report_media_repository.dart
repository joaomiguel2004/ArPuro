import 'dart:typed_data';

import 'report_media.dart';

/// Contrato para compressão, remoção de metadados EXIF, armazenamento na fila
/// offline e sincronização de fotos das denúncias quando houver Wi-Fi.
abstract interface class ReportMediaRepository {
  /// Lê os bytes de uma foto recém-capturada de forma segura.
  Future<Uint8List?> readCapturedBytes(
    String path,
    Future<Uint8List> Function() read,
  );

  /// Comprime a imagem e remove todo metadado identificável (RNF02).
  Future<PreparedReportMedia> preparePhoto(Uint8List rawBytes);

  /// Grava os bytes já sanitizados no Firestore (coleção `fotos_denuncias`)
  /// e retorna a referência guardada em `midiaGeo.fotoUrl`.
  Future<String> uploadPreparedPhoto({
    required String reportId,
    required Uint8List bytes,
  });

  /// Lê a foto de uma denúncia a partir da referência de `fotoUrl`.
  /// Retorna `null` se a referência não for do Firestore ou não existir.
  Future<Uint8List?> loadPhoto(String photoRef);

  /// Guarda localmente uma foto já sanitizada para envio posterior no Wi-Fi.
  Future<void> enqueuePendingPhoto({
    required String reportId,
    required Uint8List bytes,
  });

  /// Lista os IDs das denúncias com foto aguardando envio no aparelho.
  Future<List<PendingPhotoUpload>> loadPendingUploads();

  /// Tenta enviar fotos pendentes; para imediatamente se [canContinue] ficar
  /// falso (ex.: perda de Wi-Fi). Retorna os IDs enviados com sucesso.
  Future<List<String>> syncPendingUploads({
    required bool Function() canContinue,
    required Future<void> Function(String reportId, String photoUrl) onUploaded,
  });
}
