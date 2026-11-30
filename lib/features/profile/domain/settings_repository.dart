import 'app_settings.dart';

/// Contrato para persistência local das preferências do usuário.
abstract class SettingsRepository {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
}
