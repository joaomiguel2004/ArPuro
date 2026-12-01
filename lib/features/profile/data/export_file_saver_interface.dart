import 'dart:typed_data';

abstract interface class ExportFileSaver {
  Future<String?> saveFile({
    required String filename,
    required Uint8List bytes,
  });
}
