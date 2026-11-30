import 'dart:typed_data';

/// Imagem já comprimida e sanitizada (sem EXIF/GPS/IPTC) pronta para envio ou
/// fila offline em Wi-Fi (RNF02 e RNF04).
class PreparedReportMedia {
  final Uint8List bytes;
  final bool exifRemoved;

  const PreparedReportMedia({
    required this.bytes,
    required this.exifRemoved,
  });
}

/// Metadados de uma foto aguardando envio ao Firebase Storage via Wi-Fi.
class PendingPhotoUpload {
  final String reportId;
  final DateTime queuedAt;

  const PendingPhotoUpload({
    required this.reportId,
    required this.queuedAt,
  });
}
