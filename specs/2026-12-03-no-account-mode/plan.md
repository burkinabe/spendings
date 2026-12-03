# Étape 5.3 — Mode sans compte : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et
`flutter test` verts.

## 1. Libellé explicatif

1.1. ✅ Remplacer `accountSignedOutSubtitle` par « Non connecté — vos données
     restent sur cet appareil » (FR) et son équivalent EN (D2).
1.2. ✅ Adapter les tests de la tuile qui citent l'ancien texte.
1.3. ✅ Vérifier l'affichage à 360 dp en FR et EN (retour à la ligne, pas de
     débordement) ; ajuster `isThreeLine` / la mise en page si besoin.

## 2. Tests de parcours sans compte

2.1. ✅ Assistant de test : faux `FakeGoogleAccountService` avec une
     reconnexion silencieuse qui ne se termine jamais (D4).
2.2. ✅ Parcours dépense et revenu : ajout dans chaque situation (D1) ;
     modification, suppression et filtres restent couverts par leurs tests
     existants, qui ne touchent pas au compte.
2.3. ✅ Parcours dettes : remboursement d'une dette dans chaque situation.
2.4. ✅ Tableau de bord : résumé du mois dans chaque situation.
2.5. ✅ Mobile Money : SMS importé, validation depuis « À valider ».
2.6. ✅ Situations couvertes pour chaque parcours : plateforme non prise en
     charge ; non connecté ; connexion en échec (réseau, configuration) ;
     reconnexion silencieuse sans fin.
2.7. ✅ Démarrage : l'app s'affiche et reste utilisable pendant que la
     reconnexion silencieuse est en attente ou échoue (D4).
2.8. ✅ Garde-fou : aucun écran hors Réglages ne lit `googleAccountProvider`
     (test d'analyse du code source, simple recherche dans `lib/`).

## 3. Contrat pour l'étape 6

3.1. ✅ Ajouter à `docs/google-cloud-setup.md` (ou à un `docs/` dédié) la
     règle : sauvegarde et synchronisation seulement avec un compte
     connecté, absence de compte = état normal, jamais une erreur (D3).

## 4. Finalisation

4.1. ✅ Cocher l'étape 5.3 dans `specs/roadmap.md` avec le lien vers ce
     dossier.
4.2. Essai réel sur le Pixel sans jamais se connecter, dérouler
     `validation.md`, pousser la branche, ouvrir la pull request.

## 5. Correction : sélecteur de compte répété (D6)

5.1. ✅ Repère « déjà connecté » dans `SettingsRepository`
     (`google_account_was_connected`).
5.2. ✅ `googleAccountProvider` : reconnexion silencieuse une seule fois, et
     seulement si le repère est vrai ; plus de reprise au retour au premier
     plan ; le repère suit les connexions et déconnexions.
5.3. ✅ Tests : jamais connecté → aucune tentative ; déjà connecté → une
     tentative ; connexion / déconnexion mettent le repère à jour.
5.4. ✅ Vérifier sur le Pixel : ouvrir les Réglages sans compte ne montre
     aucun sélecteur, même après plusieurs allers-retours.
