import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'local_photo_store_interface.dart';

LocalPhotoStore createLocalPhotoStore() => _WebLocalPhotoStore();

class _WebLocalPhotoStore implements LocalPhotoStore {
  static const _prefix = 'pending_photo_bytes_';

  @override
  Future<void> write(String reportId, Uint8List bytes) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('$_prefix$reportId', base64Encode(bytes));
  }

  @override
  Future<Uint8List?> read(String reportId) async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString('$_prefix$reportId');
    if (encoded == null) return null;
    return base64Decode(encoded);
  }

  @override
  Future<List<String>> listIds() async {
    final preferences = await SharedPreferences.getInstance();
    return [
      for (final key in preferences.getKeys())
        if (key.startsWith(_prefix)) key.substring(_prefix.length),
    ];
  }

  @override
  Future<void> delete(String reportId) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove('$_prefix$reportId');
  }
}
