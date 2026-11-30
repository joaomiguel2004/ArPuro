import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/notifications_repository.dart';
import '../data/profile_repository.dart';
import '../domain/notifications_repository.dart';
import '../domain/profile_notification.dart';
import '../domain/profile_repository.dart';
import '../domain/user_profile.dart';

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => const LocalProfileRepository(),
);

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => const LocalNotificationsRepository(),
);

/// Relógio injetável para os testes.
final profileClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Resultado de um ganho de XP, usado no modal de sucesso.
class XpGain {
  final UserProfile before;
  final UserProfile after;

  const XpGain({required this.before, required this.after});

  int get gained => after.xp - before.xp;
  bool get leveledUp => after.level.number > before.level.number;
}

class UserProfileNotifier extends AsyncNotifier<UserProfile> {
  ProfileRepository get _repository => ref.read(profileRepositoryProvider);

  @override
  Future<UserProfile> build() async {
    try {
      return await _repository.load();
    } catch (_) {
      return const UserProfile();
    }
  }

  Future<UserProfile> _current() async => state.asData?.value ?? await future;

  Future<void> rename(String name) async {
    final trimmed = name.trim();
    final updated = (await _current()).copyWith(
      name: trimmed.isEmpty ? UserProfile.defaultName : trimmed,
    );
    state = AsyncData(updated);
    await _persist(updated);
  }

  /// Soma o XP de uma denúncia enviada e guarda o [reportId] no aparelho
  /// para acompanhar as confirmações que ela receber.
  Future<XpGain> registerReport({String? reportId}) async {
    final before = await _current();
    return _apply(
      before,
      before.copyWith(
        xp: before.xp + UserProfile.xpPerReport,
        reportCount: before.reportCount + 1,
        myReportIds: reportId == null || before.myReportIds.contains(reportId)
            ? null
            : [...before.myReportIds, reportId],
      ),
    );
  }

  /// "Eu também vi isso" em denúncia de outra pessoa.
  Future<XpGain> registerValidation() async {
    final before = await _current();
    return _apply(
      before,
      before.copyWith(
        xp: before.xp + UserProfile.xpPerValidation,
        validationsGiven: before.validationsGiven + 1,
      ),
    );
  }

  /// Outras pessoas confirmaram [count] vezes as suas denúncias.
  Future<XpGain> registerReceivedValidations(int count) async {
    final before = await _current();
    if (count <= 0) return XpGain(before: before, after: before);
    return _apply(
      before,
      before.copyWith(
        xp: before.xp + UserProfile.xpPerReceivedValidation * count,
        validationsReceived: before.validationsReceived + count,
      ),
    );
  }

  Future<XpGain> _apply(UserProfile before, UserProfile after) async {
    state = AsyncData(after);
    await _persist(after);
    final gain = XpGain(before: before, after: after);
    if (gain.leveledUp) {
      final level = after.level;
      await ref
          .read(profileNotificationsProvider.notifier)
          .add(
            kind: ProfileNotificationKind.levelUp,
            title: 'Você subiu para o nível ${level.number}!',
            body: 'Agora você é ${level.title}. Continue cuidando do ar.',
          );
    }
    return gain;
  }

  Future<void> _persist(UserProfile profile) async {
    try {
      await _repository.save(profile);
    } catch (_) {
      // Mantém o valor em memória se o armazenamento local falhar.
    }
  }
}

final userProfileProvider =
    AsyncNotifierProvider<UserProfileNotifier, UserProfile>(
      UserProfileNotifier.new,
    );

/// Avisos do sino do Perfil, do mais novo para o mais antigo.
class ProfileNotificationsNotifier
    extends AsyncNotifier<List<ProfileNotification>> {
  NotificationsRepository get _repository =>
      ref.read(notificationsRepositoryProvider);

  var _sequence = 0;

  @override
  Future<List<ProfileNotification>> build() async {
    try {
      return await _repository.loadNotifications();
    } catch (_) {
      return const [];
    }
  }

  Future<List<ProfileNotification>> _current() async =>
      state.asData?.value ?? await future;

  Future<void> add({
    required ProfileNotificationKind kind,
    required String title,
    required String body,
    String? reportId,
  }) async {
    final now = ref.read(profileClockProvider)();
    final notification = ProfileNotification(
      id: '${now.microsecondsSinceEpoch}-${_sequence++}',
      kind: kind,
      title: title,
      body: body,
      createdAt: now,
      reportId: reportId,
    );
    await _save([notification, ...await _current()]);
  }

  Future<void> markAllRead() async {
    final current = await _current();
    if (current.every((n) => n.read)) return;
    await _save([for (final n in current) n.read ? n : n.markRead()]);
  }

  Future<void> _save(List<ProfileNotification> notifications) async {
    final kept = notifications
        .take(LocalNotificationsRepository.maxNotifications)
        .toList();
    state = AsyncData(kept);
    try {
      await _repository.saveNotifications(kept);
    } catch (_) {
      // Mantém em memória se o armazenamento local falhar.
    }
  }
}

final profileNotificationsProvider =
    AsyncNotifierProvider<
      ProfileNotificationsNotifier,
      List<ProfileNotification>
    >(ProfileNotificationsNotifier.new);

/// Quantidade de avisos ainda não vistos (selo do sino).
final unreadNotificationsCountProvider = Provider<int>((ref) {
  final notifications =
      ref.watch(profileNotificationsProvider).asData?.value ?? const [];
  return notifications.where((n) => !n.read).length;
});
