import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'export_file_saver_interface.dart';

ExportFileSaver createExportFileSaver() => _IoExportFileSaver();

/// No Android salva na pasta pública **Downloads** (canal nativo em
/// `MainActivity.kt`). Em outras plataformas, ou se o Android recusar, salva
/// na pasta de documentos do app como alternativa.
class _IoExportFileSaver implements ExportFileSaver {
  static const _channel = MethodChannel('arpuro/downloads');

  @override
  Future<String?> saveFile({
    required String filename,
    required Uint8List bytes,
  }) async {
    final safeName = filename.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

    if (Platform.isAndroid) {
      try {
        final saved = await _channel.invokeMethod<String>('saveToDownloads', {
          'filename': safeName,
          'mimeType': _mimeTypeOf(safeName),
          'bytes': bytes,
        });
        if (saved != null) return saved;
      } on PlatformException {
        // Permissão negada ou falha de gravação: usa a pasta do app.
      } on MissingPluginException {
        // Sem o canal nativo (ex.: testes): usa a pasta do app.
      }
    }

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
    final file = File('${folder.path}/$safeName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  static String _mimeTypeOf(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.csv')) return 'text/csv';
    return 'application/octet-stream';
  }
}
