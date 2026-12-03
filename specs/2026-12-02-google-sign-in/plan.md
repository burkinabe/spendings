# Étape 5.2 — Se connecter / se déconnecter : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et
`flutter test` verts.

## 1. Dépendance et configuration

1.1. ✅ Ajouter `google_sign_in` (dernière version stable compatible) ;
     `flutter pub get`, build Android debug vert.
1.2. ✅ Constante des identifiants (`lib/core/google/google_config.dart`) :
     client Web comme identifiant serveur (D1).
1.3. ✅ Vérifier la configuration iOS (`GIDClientID`, schéma d'URL déjà dans
     `Info.plist`) sans changement de code (D7).

## 2. Service de compte

2.1. ✅ Modèle `GoogleAccount` (identifiant, nom, e-mail, URL de l'avatar) et
     erreurs typées : annulé, réseau, configuration, autre (D6).
2.2. ✅ Interface `GoogleAccountService` : `signIn`, `signInSilently`,
     `signOut`, flux du compte courant (D2).
2.3. ✅ Implémentation sur `google_sign_in`, traduisant les erreurs du
     plugin ; aucun jeton ni e-mail stocké (D4, D5).
2.4. ✅ Faux service en mémoire pour les tests.
2.5. ✅ Providers Riverpod : compte courant, actions de connexion et de
     déconnexion ; reconnexion silencieuse au démarrage et au retour au
     premier plan (D4).
2.6. ✅ Tests unitaires : connexion, annulation, erreurs traduites,
     déconnexion, reconnexion silencieuse réussie / échouée, flux du
     compte.

## 3. Écran

3.1. ✅ Tuile « Compte Google » dans les Réglages : non connecté / connecté
     (avatar, nom, e-mail), masquée hors Android et iOS (D3).
3.2. ✅ Confirmation de déconnexion ; messages d'erreur (D5, D6).
3.3. ✅ Textes FR/EN (ARB), accessibilité (étiquettes, avatar décoratif).
3.4. ✅ Tests de widget : chaque état, connexion, annulation silencieuse,
     erreur réseau et configuration, déconnexion avec confirmation,
     anglais, **360 dp** FR et EN.

## 4. Finalisation

4.1. ✅ Compléter `docs/google-cloud-setup.md` (utilisation en 5.2,
     pièges rencontrés).
4.2. ✅ Cocher 5.2 dans `specs/roadmap.md` avec le lien vers ce dossier.
4.3. ✅ Essai réel sur le Pixel, dérouler `validation.md`, pousser la
     branche, ouvrir la pull request.
