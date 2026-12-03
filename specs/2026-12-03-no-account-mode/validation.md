# Étape 5.3 — Mode sans compte : validation

La branche `feat/no-account-mode` peut être fusionnée dans `main` quand
**toutes** les cases ci-dessous sont cochées.

## 1. Vérifications automatiques (en local)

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

- [x] Formatage conformeFormatage conforme, analyse sans aucun problème.
- [x] Tous les tests passentTous les tests passent, y compris les 834 existants (adaptés si
      besoin pour le nouveau libellé).
- [x] Les parcours dépenseLes parcours dépense, revenu, dette, remboursement, tableau de bord
      et SMS collé réussissent dans les trois situations : plateforme
      non prise en charge, non connecté, connexion en échec.
- [x] L'app reste utilisable pendantL'app reste utilisable pendant qu'une reconnexion silencieuse est
      en attente ou échoue.
- [x] Le garde-fou confirmeLe garde-fou confirme qu'aucun écran hors Réglages ne lit
      `googleAccountProvider`.
- [x] La tuile non connectée afficheLa tuile non connectée affiche « vos données restent sur cet
      appareil » en FR et EN, sans débordement à 360 dp.
- [x] L'APK debug se construitL'APK debug se construit.
- [ ] La CI GitHub Actions est verte sur la branche.

## 2. Essai réel sur le Pixel, sans jamais se connecter

Avec le build debug installé et **sans** toucher à « Se connecter » :

- [ ] Ajouter une dépense, un revenu, puis les modifier et supprimer avec
      « Annuler ».
- [ ] Enregistrer une dette, y ajouter un remboursement, voir le statut et
      le solde par personne.
- [ ] Le tableau de bord affiche résumé, dettes et graphiques.
- [ ] Activer la lecture des SMS (ou coller un SMS) et valider une
      opération dans « À valider ».
- [ ] Réglages : la tuile « Compte Google » indique que les données
      restent sur l'appareil ; aucun message, carte ou fenêtre ne pousse à
      se connecter ailleurs dans l'app.
- [ ] Fermer et rouvrir l'app : les données saisies sont toujours là.

## 3. Périmètre

- [x] Aucun nouveau réglageAucun nouveau réglage, table ni écran ; rien n'est ajouté à
      `app_meta` ni à la base.
- [x] Aucun appel à l'API DriveAucun appel à l'API Drive, aucun scope `drive.appdata` demandé.
- [x] `git grep -iE`git grep -iE "client_secret|private_key"` ne renvoie rien.
- [x] `docs/google-cloud-setup.md` contient`docs/google-cloud-setup.md` contient la règle pour l'étape 6.

## 4. Finalisation

- [x] `specs/roadmap.md` : 5.3`specs/roadmap.md` : 5.3 cochée avec le lien vers
      `2026-12-03-no-account-mode`.
- [ ] Pull request ouverte, CI verte.
