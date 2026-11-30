import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'local_photo_store_interface.dart';

LocalPhotoStore createLocalPhotoStore() => _IoLocalPhotoStore();

class _IoLocalPhotoStore implements LocalPhotoStore {
  Future<Directory> _folder() async {
    Directory baseDir;
    try {
      baseDir = await getApplicationDocumentsDirectory();
    } on MissingPluginException {
      baseDir = Directory.systemTemp;
    }
    final folder = Directory('${baseDir.path}/arpuro_pending_photos');
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    return folder;
  }

  Future<File> _fileFor(String reportId) async {
    final safeId = reportId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final folder = await _folder();
    return File('${folder.path}/$safeId.jpg');
  }

  @override
  Future<void> write(String reportId, Uint8List bytes) async {
    final file = await _fileFor(reportId);
    await file.writeAsBytes(bytes, flush: true);
  }

  @override
  Future<Uint8List?> read(String reportId) async {
    final file = await _fileFor(reportId);
    if (!await file.exists()) return null;
    return file.readAsBytes();
  }

  @override
  Future<List<String>> listIds() async {
    final folder = await _folder();
    return [
      await for (final entity in folder.list())
        if (entity is File && entity.path.endsWith('.jpg'))
          entity.uri.pathSegments.last.replaceAll('.jpg', ''),
    ];
  }

  @override
  Future<void> delete(String reportId) async {
    final file = await _fileFor(reportId);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
