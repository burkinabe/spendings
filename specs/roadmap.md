# Roadmap

Ordre d'implémentation en **très petites phases**. Chaque phase se termine par une application qui compile, des tests qui passent, et quelque chose de vérifiable à l'écran.

L'ordre suit le choix : **dépenses/revenus d'abord** (en local), puis **dettes/créances**, puis **synchronisation Google Drive**, puis la publication.

---

## Étape 0 — Fondations

- **0.1 Créer le projet** — `flutter create`, structure `lib/` par fonctionnalité, `flutter_lints`, l'app démarre sur Android et iOS.
- **0.2 Socle applicatif** — Riverpod, go_router, thème Material 3, écran d'accueil vide avec navigation par onglets.
- **0.3 Internationalisation** — fichiers ARB, français par défaut, formats de date localisés.
- **0.4 Type `Money`** — montant entier en unités mineures + devise, formatage, addition/soustraction ; tests unitaires.
- **0.5 Base Drift** — base SQLite vide, mécanisme de migrations, champs communs (`id`, `updatedAt`, `deletedAt`, `deviceId`).
- **0.6 CI** — GitHub Actions : analyse + tests à chaque push.

## Étape 1 — Dépenses et revenus (local)

- **1.1 Catégories par défaut** ✅ — table `categories` pré-remplie (alimentation, transport, salaire…). Spec : [2026-11-28-default-categories](2026-11-28-default-categories/).
- **1.2 Ajouter une dépense** — formulaire montant / date / catégorie / note, enregistrement en local.
- **1.3 Liste des transactions** — liste réactive triée par date, groupée par jour.
- **1.4 Ajouter un revenu** — même formulaire avec type `income`, couleurs distinctes.
- **1.5 Modifier / supprimer** — édition, suppression logique avec « Annuler ».
- **1.6 Filtres** — par période (mois), par type, par catégorie.
- **1.7 Gérer les catégories** — créer, renommer, changer icône/couleur, archiver.
- **1.8 Devise par défaut** — réglage de la devise, appliqué aux nouvelles saisies.

## Étape 2 — Dettes et créances (local)

- **2.1 Personnes** — table `people`, ajout/édition d'une personne.
- **2.2 Enregistrer une dette ou une créance** — direction (je dois / on me doit), personne, montant, date, échéance optionnelle.
- **2.3 Listes « Je dois » / « On me doit »** — deux onglets avec le reste à payer pour chacune.
- **2.4 Ajouter un remboursement** — remboursement partiel ou total sur une dette/créance.
- **2.5 Statut calculé** — en cours / partiellement remboursé / soldé / en retard ; tests unitaires du calcul.
- **2.6 Détail d'une dette** — historique des remboursements, reste dû, modification/suppression.
- **2.7 Vue par personne** — solde net par personne (ce que je dois − ce qu'on me doit).
- **2.8 Filtres** — masquer les dettes soldées, trier par échéance.

## Étape 3 — Tableau de bord

- **3.1 Résumé du mois** — total revenus, total dépenses, solde.
- **3.2 Résumé des dettes** — total que je dois, total qu'on me doit, nombre en retard.
- **3.3 Graphique par catégorie** — répartition des dépenses du mois.
- **3.4 Évolution mensuelle** — revenus vs dépenses sur 6 mois.

## Étape 4 — Connexion Google

- **4.1 Projet Google Cloud** — API Drive activée, clients OAuth Android et iOS, scope `drive.appdata`.
- **4.2 Se connecter / se déconnecter** — Google Sign-In dans l'écran Réglages, affichage du compte connecté.
- **4.3 Mode sans compte** — l'app reste utilisable sans connexion Google (données uniquement locales).

## Étape 5 — Sauvegarde et synchronisation Google Drive

- **5.1 Client Drive** — lire, créer et mettre à jour un fichier dans `appDataFolder`.
- **5.2 Export snapshot** — sérialiser toute la base en `spendings-snapshot.json` (avec `schemaVersion`) ; tests.
- **5.3 Sauvegarde manuelle** — bouton « Sauvegarder maintenant » qui téléverse le snapshot.
- **5.4 Restauration** — à la connexion sur un nouvel appareil, proposer de restaurer depuis Drive.
- **5.5 Fusion** — fusion par enregistrement (*last-writer-wins* sur `updatedAt`, *tombstones*) ; tests unitaires des cas de conflit.
- **5.6 Synchro avec verrou optimiste** — télécharger → fusionner → téléverser, avec nouvelle tentative si le fichier distant a changé.
- **5.7 Synchro automatique** — au démarrage, au retour du réseau, et après modification (temporisée).
- **5.8 État de synchro** — indicateur « Synchronisé il y a X min » / erreur / hors-ligne.
- **5.9 Purge des tombstones** — suppression des enregistrements supprimés depuis plus de 90 jours.

## Étape 6 — Confort d'usage

- **6.1 Recherche** — recherche texte dans les notes, personnes, catégories.
- **6.2 Rappels d'échéance** — notifications locales avant l'échéance d'une dette/créance.
- **6.3 Export CSV** — export des transactions et des dettes, partage via le système.
- **6.4 Multi-devises** — totaux séparés par devise dans le tableau de bord.
- **6.5 Verrouillage** — code ou biométrie à l'ouverture (optionnel).
- **6.6 Thème sombre** — et respect du réglage système.

## Étape 7 — Publication

- **7.1 Politique de confidentialité** — page publique expliquant le stockage dans le Drive de l'utilisateur.
- **7.2 Écran de consentement OAuth** — vérification Google de l'application.
- **7.3 Identité visuelle** — icône, écran de démarrage, captures d'écran des stores.
- **7.4 Bêta fermée** — Google Play (test interne) et TestFlight.
- **7.5 Publication** — mise en ligne sur le Play Store et l'App Store.
