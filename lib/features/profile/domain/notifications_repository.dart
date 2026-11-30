import 'profile_notification.dart';

/// Persistência local dos avisos do Perfil e do último estado conhecido das
/// denúncias do usuário. Nada disso vai para o Firebase (RNF02).
abstract interface class NotificationsRepository {
  Future<List<ProfileNotification>> loadNotifications();

  Future<void> saveNotifications(List<ProfileNotification> notifications);

  Future<Map<String, TrackedReportState>> loadTrackedReports();

  Future<void> saveTrackedReports(Map<String, TrackedReportState> states);
}
