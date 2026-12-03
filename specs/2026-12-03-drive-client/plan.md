# Étape 6.1 — Client Drive : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et
`flutter test` verts.

## 1. Interface, erreurs et faux

1.1. ✅ Ajouter `googleapis`, `googleapis_auth` et `http` ; `flutter pub get`,
     build Android debug vert (D3).
1.2. ✅ Modèle `DriveFileInfo` (id, nom, modifiedTime, version, taille).
1.3. ✅ `DriveFailure` et `DriveException` : `notAuthorized`, `offline`,
     `notFound`, `modifiedElsewhere`, `quota`, `other` (D5).
1.4. ✅ Interface `DriveClient` : `findByName`, `read`, `create`, `update`
     (avec `expectedVersion`), `delete` (D1, D2).
1.5. ✅ `FakeDriveClient` en mémoire : dossier, versions, « modifié
     ailleurs », échec sur demande (D6).
1.6. ✅ Tests du faux.

## 2. Autorisation à la demande

2.1. ✅ `DriveAccessTokenSource` : jeton d'accès sans fenêtre, ou
     « non autorisé » (D4).
2.2. ✅ Implémentation sur `google_sign_in` 7 : `authorizationForScopes`
     pour l'appel normal ; nouvel essai unique sur 401.
2.3. ✅ `requestDriveAccess()` : écran de consentement (`authorizeScopes`),
     réservé à une action explicite ; refus ou annulation = « non
     autorisé » (D4).
2.4. ✅ Traduction des erreurs du plugin en `DriveFailure`.
2.5. ✅ Tests avec un faux plugin ou une source de jeton simulée : autorisé,
     non autorisé, refus, jeton expiré puis rafraîchi, annulation.

## 3. Implémentation `googleapis`

3.1. ✅ `GoogleDriveClient` sur un `http.Client` authentifié par le jeton
     (D3).
3.2. ✅ `findByName` : `spaces=appDataFolder`, filtre par nom, champs
     minimaux (D1).
3.3. ✅ `read` (`alt=media`), `create` (`parents=[appDataFolder]`),
     `update` avec contrôle de `version`, `delete` (D1, D2).
3.4. ✅ Traduction des réponses HTTP : 401/403 non autorisé ou quota, 404
     introuvable, 5xx et échecs réseau hors-ligne ou autre (D5).
3.5. ✅ Tests avec `http/testing.dart` : URL, paramètres, corps, en-têtes,
     chaque erreur, `expectedVersion` correct et périmé.

## 4. Providers et garde-fous

4.1. ✅ `driveClientProvider` dans `lib/features/account/` : `null` sans
     compte connecté, client prêt sinon (D7).
4.2. ✅ Tests : sans compte → `null`, aucune requête ; avec compte → client.
4.3. ✅ Le garde-fou « aucun écran hors compte ne lit le compte » reste vert ;
     étendre sa liste si de nouveaux noms apparaissent.

## 5. Essai réel et finalisation

5.1. ✅ `integration_test/drive_client_real_test.dart` : autorisation,
     création, lecture, mise à jour, « modifié ailleurs », suppression
     dans `spendings-drive-test.json` (D8) ; exclu de la CI.
5.2. ✅ Compléter `docs/google-cloud-setup.md` (scope demandé en 6.1,
     consentement, écran « non vérifiée ») et le tech-stack (D3).
5.3. ✅ Cocher l'étape 6.1 dans `specs/roadmap.md` avec le lien vers ce
     dossier.
5.4. Lancer l'essai réel sur le Pixel, dérouler `validation.md`, pousser
     la branche, ouvrir la pull request.
