# Étape 7.5 — Verrouillage : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et
`flutter test` verts.

## 1. Authentification et réglage

1.1. Dépendance `local_auth`, permission `USE_BIOMETRIC`, `MainActivity`
     en `FlutterFragmentActivity` (exigence du plugin), thème Android adapté.
1.2. Interface `AppAuthenticator` (`isAvailable`, `authenticate(reason)`),
     implémentation `local_auth`, `appAuthenticatorProvider`.
1.3. `AppLockSettings` : lecture/écriture de `app_lock_enabled` dans
     `app_meta` (D1) ; exclu du snapshot (test dédié).
1.4. Tests : réglage, exclusion du snapshot, faux authentificateur.

## 2. État de verrouillage

2.1. `AppLockController` (Notifier) : verrouillé au démarrage si activé ;
     `unlock()`, `lock()`, `onPaused()`, `onResumed()` avec le délai de
     60 s sur l'horloge injectable (D3).
2.2. Activation et désactivation avec authentification préalable, refus
     si appareil non sécurisé (D1, D6).
2.3. Tests unitaires (fake_async) : lancement, retour avant/après 60 s,
     authentification en cours ignorée, annulation, échec.

## 3. Interface

3.1. `AppLockGate` dans le `builder` de l'app : écran de verrou au-dessus du
     contenu ; invite automatique ; bouton « Déverrouiller » (D4).
3.2. Interrupteur dans Réglages (`app_lock_tile.dart`), messages d'erreur.
3.3. Canal `FLAG_SECURE` côté Kotlin + `SecureWindowHost` côté Dart (D5).
3.4. Textes FR/EN, `flutter gen-l10n`.
3.5. Tests de widgets : écran de verrou, déverrouillage, annulation,
     interrupteur, textes anglais, contenu non construit si verrouillé.

## 4. Documentation et finalisation

4.1. `docs/app-lock.md`, lien dans le README, roadmap 7.5 cochée.
4.2. APK debug installé sur le Pixel ; essai réel (D8) ; PR.
