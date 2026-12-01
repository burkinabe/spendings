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

- [ ] Formatage conforme, analyse sans aucun problème.
- [ ] Tous les tests passent, y compris les 703 tests existants (adaptés
      si besoin).
- [ ] Build Android debug réussi avec `permission_handler`.

## 2. Couverture attendue par les tests

- [ ] **Réglage** : désactivé par défaut ; activé après écriture ; valeur
      illisible → désactivé.
- [ ] **État** : `unavailable` hors Android ; `disabled` ; `enabled` ;
      `permissionRevoked` (réglage activé, permission retirée) sans que le
      réglage soit modifié.
- [ ] **Activation** : l'écran d'explication s'affiche avant toute
      demande ; « Plus tard » ne demande rien ; accord → activé +
      SnackBar ; refus → reste désactivé + message ; refus définitif →
      dialogue avec « Ouvrir les réglages ».
- [ ] **Points d'entrée** : tuile des Réglages dans chaque état ; carte
      « Activer » dans la boîte « À valider » tant que ce n'est pas activé,
      absente une fois activé.
- [ ] **Désactivation** : confirmation, réglage à `false`, propositions
      en attente conservées.
- [ ] **iOS** : ni tuile, ni carte, ni route.
- [ ] **Accessibilité et langues** : libellés d'accessibilité ; anglais ;
      **360 dp** FR et EN sans débordement.

## 3. Pull request et CI

- [ ] Branche poussée, pull request ouverte vers `main`.
- [ ] CI verte sur la pull request (analyse, tests, build Android).

## 4. Revue manuelle sur le Pixel 8 Pro

**Mise à jour par-dessus** la version installée, avec les vraies données
(`adb install -r`, sans désinstaller).

- [ ] Aucune donnée perdue après la mise à jour ; la lecture des SMS est
      désactivée et aucune demande de permission n'apparaît au démarrage.
- [ ] Depuis les Réglages : explication → « Autoriser » → demande
      Android → accorder : tuile « Activé », SnackBar.
- [ ] Désactiver : confirmation, tuile « Désactivé » ; « Ouvrir les
      réglages Android » ouvre la page de l'app.
- [ ] Retirer la permission dans les réglages Android, revenir : tuile
      « Autorisation retirée », carte visible dans « À valider ».
- [ ] Depuis la boîte « À valider » : refuser → message, toujours
      désactivé ; refuser à nouveau (refus définitif) → dialogue, « Ouvrir
      les réglages », accorder, revenir → activé.
- [ ] Téléphone en anglais : textes en anglais, rien ne déborde.

## 5. Conformité aux specs

- [ ] Désactivé par défaut ; permissions demandées uniquement après
      l'écran d'explication.
- [ ] Aucun SMS lu par l'app dans cette phase.
- [ ] Seules `RECEIVE_SMS` et `READ_SMS` déclarées dans le manifeste.
- [ ] Aucune modification du schéma ; seule dépendance ajoutée :
      `permission_handler`.
- [ ] Textes uniquement dans les ARB (FR, EN).
- [ ] Décisions D1–D10 de [requirements.md](requirements.md) respectées
      (ou modification notée dans ce dossier).
- [ ] `specs/roadmap.md` à jour (4.6 cochée, lien vers ce dossier).

## 6. Fusion

- [ ] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
