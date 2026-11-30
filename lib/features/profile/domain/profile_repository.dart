import 'user_profile.dart';

/// Contrato de persistência local do perfil anônimo do usuário (RNF02).
abstract interface class ProfileRepository {
  Future<UserProfile> load();

  Future<void> save(UserProfile profile);
}
