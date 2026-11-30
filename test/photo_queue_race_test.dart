import 'dart:async';
import 'dart:typed_data';

import 'package:arpuro/features/report/data/local_photo_store_interface.dart';
import 'package:arpuro/features/report/data/report_media_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryStore implements LocalPhotoStore {
  final Map<String, Uint8List> data = {};

  @override
  Future<void> write(String reportId, Uint8List bytes) async =>
      data[reportId] = bytes;

  @override
  Future<Uint8List?> read(String reportId) async => data[reportId];

  @override
  Future<void> delete(String reportId) async => data.remove(reportId);

  @override
  Future<List<String>> listIds() async => data.keys.toList();
}

/// Envio controlado pelo teste: cada chamada espera o [Completer] da vez.
class _SlowRepository extends FirebaseReportMediaRepository {
  final List<Completer<String>> calls = [];

  _SlowRepository(LocalPhotoStore store) : super(store: store);

  @override
  Future<String> uploadPreparedPhoto({
    required String reportId,
    required Uint8List bytes,
  }) {
    final completer = Completer<String>();
    calls.add(completer);
    return completer.future;
  }
}

final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0x42, 0xFF, 0xD9]);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Foto enfileirada durante um envio que falha continua na fila', () async {
    final store = _MemoryStore();
    final repo = _SlowRepository(store);
    await repo.enqueuePendingPhoto(reportId: 'a', bytes: _jpeg);

    // Começa a enviar "a"; enquanto isso, o usuário cria a denúncia "b".
    final sync = repo.syncPendingUploads(
      canContinue: () => true,
      onUploaded: (_, _) async {},
    );
    await pumpEventQueue();
    await repo.enqueuePendingPhoto(reportId: 'b', bytes: _jpeg);

    // O envio de "a" falha (ex.: regras recusaram).
    repo.calls.single.completeError(StateError('permission-denied'));
    expect(await sync, isEmpty);

    final ids = (await repo.loadPendingUploads()).map((i) => i.reportId);
    expect(ids, unorderedEquals(['a', 'b']));
  });

  test('Envio bem-sucedido tira da fila só a foto enviada', () async {
    final store = _MemoryStore();
    final repo = _SlowRepository(store);
    await repo.enqueuePendingPhoto(reportId: 'a', bytes: _jpeg);

    final sync = repo.syncPendingUploads(
      canContinue: () => true,
      onUploaded: (_, _) async {},
    );
    await pumpEventQueue();
    await repo.enqueuePendingPhoto(reportId: 'b', bytes: _jpeg);
    repo.calls.single.complete('fotos_denuncias/a');

    expect(await sync, ['a']);
    final ids = (await repo.loadPendingUploads()).map((i) => i.reportId);
    expect(ids, ['b']);
    expect(store.data.keys, ['b']);
  });

  test('Foto guardada no aparelho mas fora da fila é recuperada', () async {
    final store = _MemoryStore()..data['orfa'] = _jpeg;
    final repo = _SlowRepository(store);

    final ids = (await repo.loadPendingUploads()).map((i) => i.reportId);
    expect(ids, ['orfa']);
  });
}
