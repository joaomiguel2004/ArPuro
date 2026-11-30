import 'dart:convert';

import 'package:arpuro/features/home/presentation/home_screen.dart';
import 'package:arpuro/features/report/data/report_repository.dart';
import 'package:arpuro/features/report/domain/pollution_report.dart';
import 'package:arpuro/features/report/domain/report_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_app.dart';

PollutionReport _reportWithPhoto({
  int flags = 0,
  PhotoModeration moderation = PhotoModeration.pendente,
}) => PollutionReport(
  id: 'fire-photo',
  category: ReportCategory.queimada,
  createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
  latitude: testLocation.latitude + 0.0072,
  longitude: testLocation.longitude,
  geohash: '',
  photoUrl: 'fotos_denuncias/fire-photo',
  exifRemoved: true,
  photoFlags: flags,
  photoModeration: moderation,
);

/// PNG de 1x1 pixel.
final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

FakeReportMediaRepository _mediaWithPhoto() =>
    FakeReportMediaRepository()..uploadedBytes['fire-photo'] = _pixel;

Future<void> _openDetail(WidgetTester tester) async {
  await tester.tap(find.text('Mapa'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Atenção na Região'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Foto abre embaçada, revela ao tocar e pode ser denunciada', (
    WidgetTester tester,
  ) async {
    final repository = FakeReportRepository([_reportWithPhoto()]);
    await tester.pumpWidget(
      testApp(
        const HomeScreen(),
        reports: repository,
        reportMedia: _mediaWithPhoto(),
      ),
    );
    await tester.pumpAndSettle();
    await _openDetail(tester);

    expect(find.text('Toque para ver a foto'), findsOneWidget);
    expect(find.byType(ImageFiltered), findsOneWidget);
    await tester.tap(find.text('Toque para ver a foto'));
    await tester.pumpAndSettle();
    expect(find.text('Toque para ver a foto'), findsNothing);
    expect(find.byType(ImageFiltered), findsNothing);

    await tester.ensureVisible(find.text('Denunciar foto imprópria'));
    await tester.tap(find.text('Denunciar foto imprópria'));
    await tester.pumpAndSettle();
    expect(find.text('Denunciar foto?'), findsOneWidget);
    await tester.tap(find.text('Denunciar'));
    await tester.pumpAndSettle();

    expect(repository.photoFlags.single.reportId, 'fire-photo');
    expect(repository.photoFlags.single.sessionUid, 'anon-test-uid');
    expect(find.text('Obrigado! A foto foi denunciada para revisão.'),
        findsOneWidget);
    expect(find.text('Você denunciou esta foto'), findsOneWidget);
  });

  testWidgets('Com 3 denúncias a foto some e aparece o aviso de revisão', (
    WidgetTester tester,
  ) async {
    final repository = FakeReportRepository([_reportWithPhoto(flags: 2)]);
    await tester.pumpWidget(testApp(const HomeScreen(), reports: repository));
    await tester.pumpAndSettle();

    repository.flagPhotoByOthers('fire-photo');
    await tester.pumpAndSettle();
    await _openDetail(tester);

    expect(find.textContaining('Foto ocultada após denúncias'), findsOneWidget);
    expect(find.text('Toque para ver a foto'), findsNothing);
    expect(find.text('Denunciar foto imprópria'), findsNothing);
  });

  test('Estado da moderação segue as mesmas regras do Firestore', () {
    expect(_reportWithPhoto(flags: 2).isPhotoHidden, isFalse);
    expect(_reportWithPhoto(flags: 3).isPhotoHidden, isTrue);
    expect(
      _reportWithPhoto(flags: 5, moderation: PhotoModeration.aprovada)
          .isPhotoHidden,
      isFalse,
    );
    expect(
      _reportWithPhoto(moderation: PhotoModeration.aprovada).canFlagPhoto,
      isFalse,
    );
    expect(
      _reportWithPhoto(moderation: PhotoModeration.removida).isPhotoHidden,
      isTrue,
    );
  });

  test('ID do registro é o SHA-256 de "uid/denúncia", sem expor o UID', () {
    final id = FirestoreReportRepository.sessionHashId('uid-123', 'abc');
    // echo -n 'uid-123/abc' | sha256sum
    expect(
      id,
      '3fc6ae840a986964bf94cba0cc5a353610c0b049e1563605e39a4edaf850a765',
    );
    expect(id, isNot(contains('uid-123')));
    expect(id, FirestoreReportRepository.sessionHashId('uid-123', 'abc'));
    expect(id, isNot(FirestoreReportRepository.sessionHashId('uid-124', 'abc')));
  });
}
