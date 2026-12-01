# Étape 4.6 — Activation et permissions : validation

La branche `feat/sms-activation` peut être fusionnée dans `main` quand
**toutes** les cases ci-dessous sont cochées.

## 1. Vérifications automatiques (en local)

Sur une copie propre (fichiers suivis par git uniquement), comme en CI :

```powershell
flutter pub get
```

```powershell
dart run build_runner build
```

```powershell
dart format --output=none --set-exit-if-changed lib test
```

```powershell
flutter analyze
```

```powershell
flutter test
```

```powershell
flutter build apk --debug
```

- [x] Formatage conforme, analyse sans aucun problème.
- [x] Tous les tests passent, y compris les 703 tests existants (adaptés
      si besoin).
      → 745 tests verts sur copie propre le 2026-12-01 (703 existants,
      non modifiés, + 42 nouveaux).
- [x] Build Android debug réussi avec `permission_handler`.
      → Réussi dans le dépôt de travail au commit final ; sur la copie
      propre, le téléchargement de la bibliothèque native sqlite3 depuis
      GitHub était bloqué par l'environnement local (sans lien avec cette
      phase) : le build Android de la CI fait foi.

## 2. Couverture attendue par les tests

- [x] **Réglage** : désactivé par défaut ; activé après écriture ; valeur
      illisible → désactivé.
- [x] **État** : `unavailable` hors Android ; `disabled` ; `enabled` ;
      `permissionRevoked` (réglage activé, permission retirée) sans que le
      réglage soit modifié.
- [x] **Activation** : l'écran d'explication s'affiche avant toute
      demande ; « Plus tard » ne demande rien ; accord → activé +
      SnackBar ; refus → reste désactivé + message ; refus définitif →
      dialogue avec « Ouvrir les réglages ».
- [x] **Points d'entrée** : tuile des Réglages dans chaque état ; carte
      « Activer » dans la boîte « À valider » tant que ce n'est pas activé,
      absente une fois activé.
- [x] **Désactivation** : confirmation, réglage à `false`, propositions
      en attente conservées.
- [x] **iOS** : ni tuile, ni carte, ni route.
- [x] **Accessibilité et langues** : libellés d'accessibilité ; anglais ;
      **360 dp** FR et EN sans débordement.

## 3. Pull request et CI

- [x] Branche poussée, pull request ouverte vers `main`.
- [x] CI verte sur la pull request (analyse, tests, build Android).
      → Analyse et tests, build Android (`compileSdk = 37`) verts le
      2026-12-01 (build iOS ignoré).

## 4. Revue manuelle sur le Pixel 8 Pro

**Mise à jour par-dessus** la version installée, avec les vraies données
(`adb install -r`, sans désinstaller).

- [x] Aucune donnée perdue après la mise à jour ; la lecture des SMS est
      désactivée et aucune demande de permission n'apparaît au démarrage.
- [x] Depuis les Réglages : explication → « Autoriser » → demande
      Android → accorder : tuile « Activée », SnackBar.
- [x] Désactiver : confirmation, tuile « Désactivée » ; l'action
      « Réglages Android » du SnackBar ouvre la page de l'app.
- [x] Retirer la permission dans les réglages Android, revenir : tuile
      « Autorisation retirée », carte visible dans « À valider ».
- [x] Depuis la boîte « À valider » : refuser → message, toujours
      désactivé ; refuser à nouveau (refus définitif) → dialogue, « Ouvrir
      les réglages », accorder, revenir → activé.
- [x] Téléphone en anglais : textes en anglais, rien ne déborde.
      → Revue faite sur le Pixel 8 Pro le 2026-12-01, mise à jour
      par-dessus la version 4.5, confirmée par l'utilisateur (après
      correction du blocage de « Autoriser », voir requirements.md).

## 5. Conformité aux specs

- [x] Désactivé par défaut ; permissions demandées uniquement après
      l'écran d'explication.
- [x] Aucun SMS lu par l'app dans cette phase.
- [x] Seules `RECEIVE_SMS` et `READ_SMS` déclarées dans le manifeste.
- [x] Aucune modification du schéma ; seule dépendance ajoutée :
      `permission_handler`.
- [x] Textes uniquement dans les ARB (FR, EN).
- [x] Décisions D1–D10 de [requirements.md](requirements.md) respectées
      (ou modification notée dans ce dossier).
      → D3 (route de premier niveau `/mobile-money-sms`), D7 (dialogue à
      deux boutons, « Réglages Android » dans le SnackBar), D2 (texte de
      la carte quand la permission est retirée), `compileSdk = 37` : notés
      dans requirements.md.
- [x] `specs/roadmap.md` à jour (4.6 cochée, lien vers ce dossier).

## 6. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
