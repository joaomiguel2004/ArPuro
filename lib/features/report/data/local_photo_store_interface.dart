import 'dart:typed_data';

/// Persistência local temporária dos bytes de fotos comprimidas aguardando Wi-Fi.
abstract interface class LocalPhotoStore {
  Future<void> write(String reportId, Uint8List bytes);
  Future<Uint8List?> read(String reportId);
  Future<void> delete(String reportId);
}
