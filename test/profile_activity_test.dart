import 'package:arpuro/features/profile/domain/profile_notification.dart';
import 'package:arpuro/features/profile/presentation/profile_providers.dart';
import 'package:arpuro/features/profile/presentation/profile_screen.dart';
import 'package:arpuro/features/profile/presentation/report_activity_tracker.dart';
import 'package:arpuro/features/report/domain/pollution_report.dart';
import 'package:arpuro/features/report/domain/report_models.dart';
import 'package:arpuro/features/report/presentation/report_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_app.dart';

ProviderContainer _container(FakeReportRepository repository) {
  final container = ProviderContainer(
    overrides: [reportRepositoryProvider.overrideWithValue(repository)],
  );
  // Mantém o tracker ligado, como a HomeScreen faz no app.
  container.listen(reportActivityTrackerProvider, (_, _) {});
  return container;
}

Future<String> _sendReport(
  ProviderContainer container,
  FakeReportRepository repository,
) async {
  final id = await repository.create(
    NewReportInput(
      category: ReportCategory.queimada,
      createdAt: DateTime.now(),
      latitude: testLocation.latitude,
      longitude: testLocation.longitude,
    ),
  );
  await container
      .read(userProfileProvider.notifier)
      .registerReport(reportId: id);
  await pumpEventQueue();
  return id;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Confirmações de outras pessoas viram aviso, XP e nível, sem repetir '
      'ao reabrir o app', () async {
    final repository = FakeReportRepository(<PollutionReport>[]);
    var container = _container(repository);

    final id = await _sendReport(container, repository);
    var profile = await container.read(userProfileProvider.future);
    expect(profile.myReportIds, [id]);
    expect(profile.xp, 50);
    // A própria denúncia não gera aviso.
    expect(await container.read(profileNotificationsProvider.future), isEmpty);

    // Duas pessoas confirmam: +2 validações recebidas e +10 XP.
    repository.confirmByOthers(id, times: 2);
    await pumpEventQueue();
    profile = container.read(userProfileProvider).requireValue;
    expect(profile.validationsReceived, 2);
    expect(profile.xp, 60);
    var notifications = container
        .read(profileNotificationsProvider)
        .requireValue;
    expect(notifications, hasLength(1));
    expect(notifications.single.kind, ProfileNotificationKind.reportConfirmed);
    expect(notifications.single.title, '2 pessoas confirmaram sua denúncia');
    expect(notifications.single.body, 'Queimada: agora são 3 relatos.');
    expect(container.read(unreadNotificationsCountProvider), 1);

    // Mais 8 confirmações levam a 100 XP: nível 2.
    repository.confirmByOthers(id, times: 8);
    await pumpEventQueue();
    profile = container.read(userProfileProvider).requireValue;
    expect(profile.xp, 100);
    expect(profile.level.number, 2);
    notifications = container.read(profileNotificationsProvider).requireValue;
    expect(notifications.map((n) => n.kind), [
      ProfileNotificationKind.levelUp,
      ProfileNotificationKind.reportConfirmed,
      ProfileNotificationKind.reportConfirmed,
    ]);
    expect(notifications.first.title, 'Você subiu para o nível 2!');

    // Resolução também avisa, mas só com 3 votos "Foi resolvido".
    repository.voteResolvedByOthers(id, times: 2);
    await pumpEventQueue();
    expect(
      container.read(profileNotificationsProvider).requireValue,
      hasLength(3),
    );
    repository.voteResolvedByOthers(id);
    await pumpEventQueue();
    notifications = container.read(profileNotificationsProvider).requireValue;
    expect(notifications.first.kind, ProfileNotificationKind.reportResolved);
    expect(notifications, hasLength(4));

    // Reabrir o app não conta as mesmas mudanças de novo.
    container.dispose();
    container = _container(repository);
    await container.read(userProfileProvider.future);
    await pumpEventQueue();
    expect(container.read(userProfileProvider).requireValue.xp, 100);
    expect(
      container.read(profileNotificationsProvider).requireValue,
      hasLength(4),
    );
    container.dispose();
  });

  test('"Eu também vi isso" soma validação feita e XP', () async {
    final container = _container(FakeReportRepository());
    final gain = await container
        .read(userProfileProvider.notifier)
        .registerValidation();
    expect(gain.gained, 10);
    expect(gain.after.validationsGiven, 1);
    container.dispose();
  });

  testWidgets('Perfil mostra validações e abre as notificações pelo sino', (
    WidgetTester tester,
  ) async {
    final repository = FakeReportRepository(<PollutionReport>[]);
    await tester.pumpWidget(
      testApp(const ProfileScreen(), reports: repository),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ProfileScreen)),
    );
    container.listen(reportActivityTrackerProvider, (_, _) {});

    expect(find.text('Validações recebidas'), findsOneWidget);
    expect(find.text('Validações feitas'), findsOneWidget);
    expect(find.bySemanticsLabel('Notificações'), findsOneWidget);

    await tester.runAsync(() async {
      final id = await _sendReport(container, repository);
      repository.confirmByOthers(id);
      await pumpEventQueue();
      await container.read(userProfileProvider.notifier).registerValidation();
    });
    await tester.pumpAndSettle();

    // 1 denúncia, 1 validação recebida, 1 validação feita, 50 + 5 + 10 XP.
    expect(find.text('65'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Notificações, 1 não lida(s)'),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.notifications_none_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Alguém confirmou sua denúncia'), findsOneWidget);
    expect(find.text('Queimada: agora são 2 relatos.'), findsOneWidget);
    expect(find.textContaining('Nova'), findsOneWidget);

    // Ao abrir a lista, o selo some.
    expect(container.read(unreadNotificationsCountProvider), 0);
  });
}
