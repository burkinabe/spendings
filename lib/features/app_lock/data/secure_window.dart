import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Masque le contenu de la fenêtre dans les applications récentes et les
/// captures d'écran (FLAG_SECURE, D5 de l'étape 7.5).
abstract interface class SecureWindow {
  Future<void> setSecure(bool secure);
}

/// Plateforme sans masquage (tests, bureau, web).
class NoSecureWindow implements SecureWindow {
  const NoSecureWindow();

  @override
  Future<void> setSecure(bool secure) async {}
}

/// Canal Android vers `SecureWindowChannel.kt`.
class ChannelSecureWindow implements SecureWindow {
  static const _channel = MethodChannel('com.veemit.spendings/secure_window');

  @override
  Future<void> setSecure(bool secure) async {
    try {
      await _channel.invokeMethod<void>('setSecure', secure);
    } on PlatformException {
      // Sans effet : au pire l'aperçu reste visible, l'écran de verrou
      // protège toujours l'accès.
    } on MissingPluginException {
      // Idem (hors Android).
    }
  }
}

final secureWindowProvider = Provider<SecureWindow>(
  (ref) => !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? ChannelSecureWindow()
      : const NoSecureWindow(),
);
