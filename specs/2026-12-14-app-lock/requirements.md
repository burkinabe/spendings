# Étape 7.5 — Verrouillage : exigences

Branche : `feat/app-lock` · Roadmap : étape 7.5 · Date : 2026-12-14

## Contexte

Spendings contient des données financières personnelles (dépenses, dettes,
personnes). Rien ne les protège aujourd'hui si quelqu'un d'autre tient le
téléphone déverrouillé. 7.5 ajoute un **verrouillage optionnel** de l'app, via
l'écran de verrouillage d'Android (biométrie ou PIN/schéma/mot de passe de
l'appareil).

Règles reprises : textes uniquement via les ARB (FR, EN) ; rien du contenu
n'est journalisé ; pas de migration de table ; le réglage est local à
l'appareil et **n'entre pas dans le snapshot** de sauvegarde.

## Périmètre

### Inclus

1. **Interrupteur « Verrouiller l'app »** dans Réglages, désactivé par
   défaut ; activation après une authentification réussie (D1).
2. **Authentification par l'écran de verrouillage Android** (biométrie ou
   identifiants de l'appareil) via `local_auth` ; aucun code propre à l'app
   (D2).
3. **Moment du verrouillage** : au lancement, et au retour au premier plan
   après plus d'une minute en arrière-plan (D3).
4. **Écran de verrou** plein écran, au-dessus de toute l'app, avec bouton
   « Déverrouiller » et invite automatique à l'affichage (D4).
5. **Contenu masqué** dans le sélecteur d'applications et les captures
   d'écran quand le verrouillage est activé (`FLAG_SECURE`) (D5).
6. Appareil sans écran de verrouillage configuré : activation refusée avec
   message explicatif (D6).
7. Textes FR/EN, accessibilité.
8. **Essai réel** sur le Pixel (D8).

### Exclus

- Code PIN propre à l'app, questions secrètes, réinitialisation du code.
- Délai de verrouillage réglable, verrouillage immédiat à chaque sortie.
- Verrouillage de l'écran de choix de compte Google, des notifications de
  rappel (7.2) : leur texte reste celui déjà affiché par Android.
- Chiffrement de la base de données.
- Synchronisation du réglage entre appareils.

## Décisions

- **D1. Réglage.** Clé `app_lock_enabled` dans `app_meta` (« 1 » / absente),
  lue au démarrage avant le premier écran pour éviter tout flash du
  contenu. Local, jamais exporté dans le snapshot ni synchronisé. Activer :
  authentification d'abord ; échec ou annulation : l'interrupteur reste
  éteint. Désactiver : authentification d'abord également.
- **D2. Méthode.** `local_auth` avec `biometricOnly: false` : biométrie ou
  identifiants de l'appareil. Aucun secret stocké par l'app. Une interface
  `AppAuthenticator` isole le plugin pour les tests (faux authentificateur).
- **D3. Moment.** Verrouillé au lancement à froid. Mis en arrière-plan
  (`AppLifecycleState.paused`), l'instant est mémorisé ; au retour
  (`resumed`), si plus de **60 s** se sont écoulées (horloge de l'app,
  injectable), l'app se verrouille. Une authentification en cours (fenêtre
  système) ne compte pas comme une sortie. Le délai est une constante.
- **D4. Écran de verrou.** Superposé au `Navigator` via le `builder` de
  l'app : le contenu n'est pas construit tant que l'app est verrouillée.
  Icône, titre, bouton « Déverrouiller ». L'invite système s'ouvre à
  l'affichage ; annulée, l'écran reste et le bouton la relance. Le bouton
  retour d'Android ne contourne pas l'écran (il quitte l'app).
- **D5. Aperçu masqué.** Un canal de plateforme minimal (`MethodChannel`)
  pose ou retire `FLAG_SECURE` sur la fenêtre de `MainActivity` selon le
  réglage, appliqué dès le démarrage et à chaque changement. Conséquence
  assumée : plus de capture d'écran tant que le verrouillage est actif.
- **D6. Appareil non sécurisé.** Si `local_auth` signale qu'aucune
  méthode n'est disponible, l'interrupteur reste éteint et un message
  invite à configurer un écran de verrouillage. Si le verrouillage est
  actif et que l'appareil perd son écran de verrouillage, l'app reste
  utilisable (pas de blocage définitif) et le message est affiché.
- **D7. Données et confidentialité.** Aucune donnée de transaction
  journalisée ; le résultat de l'authentification n'est ni stocké ni
  envoyé ; aucune permission supplémentaire hormis `USE_BIOMETRIC`.
- **D8. Validation réelle.** Sur le Pixel : activer (invite), quitter et
  revenir avant puis après 1 minute, redémarrer l'app, annuler l'invite,
  vérifier l'aperçu masqué dans les applications récentes, désactiver.
