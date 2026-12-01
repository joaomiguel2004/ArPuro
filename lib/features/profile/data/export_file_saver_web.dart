import 'dart:typed_data';

import 'export_file_saver_interface.dart';

ExportFileSaver createExportFileSaver() => _WebExportFileSaver();

class _WebExportFileSaver implements ExportFileSaver {
  @override
  Future<String?> saveFile({
    required String filename,
    required Uint8List bytes,
  }) async => null;
}
