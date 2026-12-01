/// État de la lecture des SMS Mobile Money (D6 et D9 de la phase 4.6).
enum MobileMoneySmsState {
  /// Plateforme sans lecture des SMS (iOS…) : tout est masqué (D8).
  unavailable,

  /// Réglage désactivé (valeur par défaut).
  disabled,

  /// Réglage activé et permission accordée : l'app peut lire les SMS.
  enabled,

  /// Réglage activé mais permission retirée depuis Android.
  permissionRevoked;

  /// Combine disponibilité, réglage et permission. [permissionGranted]
  /// n'est consulté que si le réglage est activé.
  static MobileMoneySmsState resolve({
    required bool available,
    required bool settingEnabled,
    required bool permissionGranted,
  }) {
    if (!available) return unavailable;
    if (!settingEnabled) return disabled;
    return permissionGranted ? enabled : permissionRevoked;
  }

  /// Vrai seulement quand l'app peut lire les SMS (utilisé dès 4.7).
  bool get canReadSms => this == enabled;
}
