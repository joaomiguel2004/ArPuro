import 'package:arpuro/features/camera/domain/captured_photo.dart';
import 'package:arpuro/features/home/presentation/home_screen.dart';
import 'package:arpuro/features/profile/presentation/profile_screen.dart';
import 'package:camera/camera.dart' show XFile;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_app.dart';

void main() {
  testWidgets(
    'RNF05: principais telas permanecem sem overflow em tela compacta (320x568) com escala de fonte 1.3x',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        testApp(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.3),
              ),
              child: child!,
            ),
            home: HomeScreen(
              openCamera: (_) async => CapturedPhoto(
                file: XFile('fake/photo.jpg'),
                capturedAt: DateTime(2026, 11, 30, 10, 0),
                latitude: -10.9472,
                longitude: -37.0731,
              ),
            ),
          ),
          wrapInMaterialApp: false,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Aba Mapa
      await tester.tap(find.text('Mapa'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Abre modal de detalhes do foco em 320x568 com fonte 1.3x
      await tester.tap(find.text('Atenção na Região'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Fechar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fechar'));
      await tester.pumpAndSettle();
      expect(find.text('Fechar'), findsNothing);

      // Aba Saúde e modal de Previsão Sazonal em 320x568
      await tester.tap(find.text('Saúde'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Tendência'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tendência'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Entendi, preparar inalador'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Entendi, preparar inalador'));
      await tester.pumpAndSettle();

      // Fluxo da Câmera -> Nova Denúncia em 320x568
      await tester.tap(find.byIcon(Icons.camera_alt_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Nova Denúncia'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Volta ao Início e abre Perfil
      await tester.tap(find.text('Início'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('U'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
