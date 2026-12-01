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
    final encoded = base64Encode(bytes);
    try {
      await preferences.setString('$_prefix$reportId', encoded);
    } catch (_) {
      // No navegador o localStorage (~5 MB) pode lotar se houver muitas fotos
      // pendentes sem Wi-Fi; remove apenas o item mais antigo se necessário.
      final keys = preferences
          .getKeys()
          .where((k) => k.startsWith(_prefix) && k != '$_prefix$reportId')
          .toList();
      if (keys.isNotEmpty) {
        await preferences.remove(keys.first);
        try {
          await preferences.setString('$_prefix$reportId', encoded);
        } catch (_) {
          // Não derruba o fluxo de denúncia caso o navegador rejeite gravação.
        }
      }
    }
  }

  @override
  Future<Uint8List?> read(String reportId) async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString('$_prefix$reportId');
    if (encoded == null) return null;
    try {
      return base64Decode(encoded);
    } catch (_) {
      return null;
    }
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
