import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

/// Ativa o Firebase App Check de forma resiliente: nunca impede a abertura do
/// app antes da configuração das chaves no Console, mas passa a enviar tokens
/// válidos (Play Integrity / Debug / reCAPTCHA) assim que habilitado.
class AppCheckService {
  static const _webSiteKey = String.fromEnvironment('APP_CHECK_WEB_SITE_KEY');

  static Future<void> activateSafely() async {
    try {
      await FirebaseAppCheck.instance.activate(
        androidProvider: kDebugMode
            ? AndroidProvider.debug
            : AndroidProvider.playIntegrity,
        appleProvider: kDebugMode
            ? AppleProvider.debug
            : AppleProvider.appAttestWithDeviceCheckFallback,
        webProvider: _webSiteKey.isEmpty
            ? null
            : ReCaptchaV3Provider(_webSiteKey),
      );
      await FirebaseAppCheck.instance.setTokenAutoRefreshEnabled(true);
    } catch (error) {
      debugPrint('Firebase App Check em modo opcional: $error');
    }
  }
}
