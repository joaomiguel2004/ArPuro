import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// `true` quando o aparelho tem alguma rede (Wi-Fi, dados móveis, cabo).
///
/// Ter rede não garante acesso à internet, mas é o sinal usado para avisar
/// que a denúncia ficará salva no aparelho. O envio em si é feito pelo
/// cache offline do Firestore assim que o servidor responder.
final isOnlineProvider = StreamProvider<bool>((ref) async* {
  final connectivity = Connectivity();
  bool hasNetwork(List<ConnectivityResult> results) =>
      results.any((result) => result != ConnectivityResult.none);

  yield hasNetwork(await connectivity.checkConnectivity());
  yield* connectivity.onConnectivityChanged.map(hasNetwork);
});
