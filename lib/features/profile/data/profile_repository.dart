import 'package:shared_preferences/shared_preferences.dart';

import '../domain/profile_repository.dart';
import '../domain/user_profile.dart';

/// Salva nome, XP, contadores e IDs das denúncias só no aparelho
/// (`shared_preferences`). Nada disso é enviado ao Firebase.
class LocalProfileRepository implements ProfileRepository {
  static const _nameKey = 'profile_name';
  static const _xpKey = 'profile_xp';
  static const _reportCountKey = 'profile_report_count';
  static const _validationsGivenKey = 'profile_validations_given';
  static const _validationsReceivedKey = 'profile_validations_received';
  static const _myReportIdsKey = 'profile_my_report_ids';

  const LocalProfileRepository();

  @override
  Future<UserProfile> load() async {
    final preferences = await SharedPreferences.getInstance();
    final name = preferences.getString(_nameKey)?.trim();
    return UserProfile(
      name: name == null || name.isEmpty ? UserProfile.defaultName : name,
      xp: preferences.getInt(_xpKey) ?? 0,
      reportCount: preferences.getInt(_reportCountKey) ?? 0,
      validationsGiven: preferences.getInt(_validationsGivenKey) ?? 0,
      validationsReceived: preferences.getInt(_validationsReceivedKey) ?? 0,
      myReportIds: preferences.getStringList(_myReportIdsKey) ?? const [],
    );
  }

  @override
  Future<void> save(UserProfile profile) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_nameKey, profile.name);
    await preferences.setInt(_xpKey, profile.xp);
    await preferences.setInt(_reportCountKey, profile.reportCount);
    await preferences.setInt(_validationsGivenKey, profile.validationsGiven);
    await preferences.setInt(
      _validationsReceivedKey,
      profile.validationsReceived,
    );
    await preferences.setStringList(_myReportIdsKey, profile.myReportIds);
  }
}
