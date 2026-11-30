import 'dart:convert';
import 'dart:typed_data';

import 'package:arpuro/core/utils/exif_sanitizer.dart';
import 'package:arpuro/features/report/data/local_photo_store.dart';
import 'package:arpuro/features/report/data/report_media_repository.dart';
import 'package:arpuro/features/report/data/report_model.dart';
import 'package:arpuro/features/report/domain/pollution_report.dart';
import 'package:arpuro/features/report/domain/report_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryPhotoStore implements LocalPhotoStore {
  final Map<String, Uint8List> files = {};

  @override
  Future<void> delete(String reportId) async => files.remove(reportId);

  @override
  Future<List<String>> listIds() async => files.keys.toList();

  @override
  Future<Uint8List?> read(String reportId) async => files[reportId];

  @override
  Future<void> write(String reportId, Uint8List bytes) async =>
      files[reportId] = bytes;
}

Uint8List _segment(int marker, List<int> payload) {
  final length = payload.length + 2;
  return Uint8List.fromList([
    0xFF,
    marker,
    (length >> 8) & 0xFF,
    length & 0xFF,
    ...payload,
  ]);
}

Uint8List _buildSampleJpegWithExif() {
  final exifPayload = [
    ...ascii.encode('Exif'),
    0x00,
    0x00,
    ...ascii.encode('GPS_LAT_-10.94_CAMERA_MODEL'),
  ];
  return Uint8List.fromList([
    0xFF, 0xD8, // SOI
    ..._segment(0xE0, ascii.encode('JFIF\x00\x01\x01')),
    ..._segment(0xE1, exifPayload), // APP1 EXIF
    ..._segment(0xED, ascii.encode('IPTC_AUTHOR_TEST')), // APP13 IPTC
    ..._segment(0xFE, ascii.encode('COMENTARIO_SECRETO')), // COM
    ..._segment(0xC0, [8, 0, 1, 0, 1, 1, 1, 17, 0]), // SOF0
    ..._segment(0xDA, [1, 1, 0, 0, 63, 0]), // SOS
    0x11, 0x22, 0x33, // Dados codificados
    0xFF, 0xD9, // EOI
  ]);
}

Uint8List _pngChunk(String type, List<int> data) {
  final len = data.length;
  return Uint8List.fromList([
    (len >> 24) & 0xFF,
    (len >> 16) & 0xFF,
    (len >> 8) & 0xFF,
    len & 0xFF,
    ...ascii.encode(type),
    ...data,
    0, 0, 0, 0, // CRC simplificado para estrutura de teste
  ]);
}

Uint8List _buildSamplePngWithMetadata() {
  return Uint8List.fromList([
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
    ..._pngChunk('IHDR', List<int>.filled(13, 1)),
    ..._pngChunk('eXIf', ascii.encode('GPS_EXIF_DATA')),
    ..._pngChunk('tEXt', ascii.encode('Author\x00Tester')),
    ..._pngChunk('IDAT', [0x78, 0x9C, 0x03, 0x00]),
    ..._pngChunk('IEND', const []),
  ]);
}

void main() {
  test('RNF02: remove segmentos EXIF, IPTC e comentários de JPEG mantendo dados da imagem', () {
    final raw = _buildSampleJpegWithExif();
    expect(hasMetadataSegments(raw), isTrue);

    final sanitized = stripImageMetadata(raw);
    expect(hasMetadataSegments(sanitized), isFalse);

    final textView = latin1.decode(sanitized, allowInvalid: true);
    expect(textView, contains('JFIF'));
    expect(textView, isNot(contains('Exif')));
    expect(textView, isNot(contains('GPS_LAT')));
    expect(textView, isNot(contains('IPTC_AUTHOR')));
    expect(textView, isNot(contains('COMENTARIO_SECRETO')));
    // SOI e EOI preservados.
    expect(sanitized.sublist(0, 2), [0xFF, 0xD8]);
    expect(sanitized.sublist(sanitized.length - 2), [0xFF, 0xD9]);
  });

  test('RNF02: remove chunks eXIf e tEXt de imagens PNG', () {
    final raw = _buildSamplePngWithMetadata();
    expect(hasMetadataSegments(raw), isTrue);

    final sanitized = stripImageMetadata(raw);
    expect(hasMetadataSegments(sanitized), isFalse);

    final textView = latin1.decode(sanitized, allowInvalid: true);
    expect(textView, contains('IHDR'));
    expect(textView, contains('IDAT'));
    expect(textView, contains('IEND'));
    expect(textView, isNot(contains('GPS_EXIF_DATA')));
    expect(textView, isNot(contains('Tester')));
  });

  test('RNF02: preparePhoto comprime, sanitiza EXIF e ReportModel registra semExif=true', () async {
    SharedPreferences.setMockInitialValues({});
    final raw = _buildSampleJpegWithExif();
    var compressorCalled = false;

    final repo = FirebaseReportMediaRepository(
      store: _InMemoryPhotoStore(),
      compress: (bytes) async {
        compressorCalled = true;
        return bytes;
      },
    );

    final prepared = await repo.preparePhoto(raw);
    expect(compressorCalled, isTrue);
    expect(prepared.exifRemoved, isTrue);
    expect(hasMetadataSegments(prepared.bytes), isFalse);

    final doc = ReportModel.newDocument(
      NewReportInput(
        category: ReportCategory.queimada,
        createdAt: DateTime(2026, 11, 30, 10, 0),
        latitude: -10.9472,
        longitude: -37.0731,
        exifRemoved: prepared.exifRemoved,
      ),
    );
    final midiaGeo = doc['midiaGeo'] as Map<String, dynamic>;
    expect(midiaGeo['semExif'], isTrue);
  });
}
