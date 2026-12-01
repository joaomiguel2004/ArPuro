import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'export_file_saver_interface.dart';

ExportFileSaver createExportFileSaver() => _IoExportFileSaver();

class _IoExportFileSaver implements ExportFileSaver {
  @override
  Future<String?> saveFile({
    required String filename,
    required Uint8List bytes,
  }) async {
    Directory baseDir;
    try {
      baseDir = await getApplicationDocumentsDirectory();
    } on MissingPluginException {
      baseDir = Directory.systemTemp;
    }
    final folder = Directory('${baseDir.path}/arpuro_exports');
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    final safeName = filename.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final file = File('${folder.path}/$safeName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}
