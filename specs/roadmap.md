# Roadmap

Ordre d'implémentation en **très petites phases**. Chaque phase se termine par une application qui compile, des tests qui passent, et quelque chose de vérifiable à l'écran.

L'ordre suit le choix : **dépenses/revenus d'abord** (en local), puis **dettes/créances**, le **tableau de bord**, le **suivi Mobile Money par SMS** (Android), puis la **synchronisation Google Drive**, puis la publication.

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
- **1.2 Ajouter une dépense** ✅ — formulaire montant / date / catégorie / note, enregistrement en local. Spec : [2026-11-28-add-expense](2026-11-28-add-expense/).
- **1.3 Liste des transactions** ✅ — liste réactive triée par date, groupée par jour. Spec : [2026-11-28-transaction-list](2026-11-28-transaction-list/).
- **1.4 Ajouter un revenu** ✅ — même formulaire avec type `income`, couleurs distinctes. Spec : [2026-11-29-add-income](2026-11-29-add-income/).
- **1.5 Modifier / supprimer** ✅ — édition, suppression logique avec « Annuler ». Spec : [2026-11-29-edit-transaction](2026-11-29-edit-transaction/).
- **1.6 Filtres** ✅ — par période (mois), par type, par catégorie. Spec : [2026-11-29-transaction-filters](2026-11-29-transaction-filters/).
- **1.7 Gérer les catégories** ✅ — créer, renommer, changer icône/couleur, archiver. Spec : [2026-11-29-manage-categories](2026-11-29-manage-categories/).
- **1.8 Devise par défaut** ✅ — réglage de la devise, appliqué aux nouvelles saisies. Spec : [2026-11-29-default-currency](2026-11-29-default-currency/).

## Étape 2 — Dettes et créances (local)

- **2.1 Personnes** ✅ — table `people`, ajout/édition d'une personne. Spec : [2026-11-29-people](2026-11-29-people/).
- **2.2 Enregistrer une dette ou une créance** ✅ — direction (je dois / on me doit), personne, montant, date, échéance optionnelle. Spec : [2026-11-29-record-debt](2026-11-29-record-debt/).
- **2.3 Listes « Je dois » / « On me doit »** ✅ — deux onglets avec le reste à payer pour chacune. Spec : [2026-11-29-debt-lists](2026-11-29-debt-lists/).
- **2.4 Ajouter un remboursement** ✅ — remboursement partiel ou total sur une dette/créance. Spec : [2026-11-29-add-repayment](2026-11-29-add-repayment/).
- **2.5 Statut calculé** ✅ — en cours / partiellement remboursé / soldé / en retard ; tests unitaires du calcul. Spec : [2026-11-29-debt-status](2026-11-29-debt-status/).
- **2.6 Détail d'une dette** ✅ — historique des remboursements, reste dû, modification/suppression. Spec : [2026-11-29-debt-detail](2026-11-29-debt-detail/).
- **2.7 Vue par personne** ✅ — solde net par personne (ce qu'on me doit − ce que je dois). Spec : [2026-11-29-person-balance](2026-11-29-person-balance/).
- **2.8 Filtres** ✅ — masquer les dettes soldées, trier par échéance. Spec : [2026-11-29-debt-filters](2026-11-29-debt-filters/).

## Étape 3 — Tableau de bord

- **3.1 Résumé du mois** ✅ — total revenus, total dépenses, solde. Spec : [2026-11-30-month-summary](2026-11-30-month-summary/).
- **3.2 Résumé des dettes** ✅ — total que je dois, total qu'on me doit, nombre en retard. Spec : [2026-11-30-debt-summary](2026-11-30-debt-summary/).
- **3.3 Graphique par catégorie** ✅ — répartition des dépenses du mois. Spec : [2026-11-30-category-chart](2026-11-30-category-chart/).
- **3.4 Évolution mensuelle** ✅ — revenus vs dépenses sur 6 mois. Spec : [2026-11-30-monthly-trend](2026-11-30-monthly-trend/).

## Étape 4 — Mobile Money par SMS (Android)

- **4.1 Transactions avec source** ✅ — colonnes `source` (`manual`/`sms`) et `externalRef` sur `transactions`, catégorie par défaut « Frais Mobile Money ». Spec : [2026-11-30-transaction-source](2026-11-30-transaction-source/).
- **4.2 Parseur Orange Money** ✅ — fonction pure SMS → transaction détectée (sens, montant, frais, contrepartie, référence), Burkina Faso ; tests sur fixtures anonymisées. Spec : [2026-11-30-orange-money-parser](2026-11-30-orange-money-parser/).
- **4.3 Parseur Moov Money et point d'entrée** ✅ — parseur Moov Money Burkina Faso, mêmes tests ; `parseMobileMoneySms` choisit le parseur d'après l'expéditeur. Wave et MTN MoMo reportés en 7.7. Spec : [2026-11-30-mobile-money-parsers](2026-11-30-mobile-money-parsers/).
- **4.4 Table `sms_imports` et dédoublonnage** ✅ — stockage local non synchronisé, référence opérateur ou empreinte, `importSms` ; tests. Spec : [2026-11-30-sms-imports](2026-11-30-sms-imports/).
- **4.5 Boîte « À valider »** ✅ — liste des transactions détectées, validation en un geste (catégorie suggérée), ignorer, annuler ; frais en dépense séparée ; « Coller un SMS ». Spec : [2026-11-30-sms-inbox](2026-11-30-sms-inbox/).
- **4.6 Activation et permissions** ✅ — écran d'explication, demande `RECEIVE_SMS` / `READ_SMS`, réglage pour désactiver ; masqué sur iOS. Spec : [2026-12-01-sms-activation](2026-12-01-sms-activation/).
- **4.7 Réception en temps réel** ✅ — canal natif Kotlin (`BroadcastReceiver`), file d'attente quand l'app est fermée, traitement à l'ouverture. Spec : [2026-12-01-sms-receiver](2026-12-01-sms-receiver/).
- **4.8 Import ponctuel** ✅ — lecture des anciens SMS sur une période choisie, sans doublon. Spec : [2026-12-01-sms-history-import](2026-12-01-sms-history-import/).

## Étape 5 — Connexion Google

- **5.1 Projet Google Cloud** ✅ — API Drive activée, clients OAuth Android et iOS, scope `drive.appdata`. Spec : [2026-12-02-google-cloud-project](2026-12-02-google-cloud-project/).
- **5.2 Se connecter / se déconnecter** ✅ — Google Sign-In dans l'écran Réglages, affichage du compte connecté. Spec : [2026-12-02-google-sign-in](2026-12-02-google-sign-in/).
- **5.3 Mode sans compte** ✅ — l'app reste utilisable sans connexion Google (données uniquement locales). Spec : [2026-12-03-no-account-mode](2026-12-03-no-account-mode/).

## Étape 6 — Sauvegarde et synchronisation Google Drive

- **6.1 Client Drive** ✅ — lire, créer et mettre à jour un fichier dans `appDataFolder`. Spec : [2026-12-03-drive-client](2026-12-03-drive-client/).
- **6.2 Export snapshot** ✅ — sérialiser toute la base en `spendings-snapshot.json` (avec `schemaVersion`) ; tests. Spec : [2026-12-03-snapshot-export](2026-12-03-snapshot-export/).
- **6.3 Sauvegarde manuelle** ✅ — bouton « Sauvegarder maintenant » qui téléverse le snapshot. Spec : [2026-12-03-manual-backup](2026-12-03-manual-backup/).
- **6.4 Restauration** ✅ — à la connexion sur un nouvel appareil, proposer de restaurer depuis Drive. Spec : [2026-12-04-restore-backup](2026-12-04-restore-backup/).
- **6.5 Fusion** ✅ — fusion par enregistrement (*last-writer-wins* sur `updatedAt`, *tombstones*) ; tests unitaires des cas de conflit. Spec : [2026-12-04-snapshot-merge](2026-12-04-snapshot-merge/).
- **6.6 Synchro avec verrou optimiste** ✅ — télécharger → fusionner → téléverser, avec nouvelle tentative si le fichier distant a changé. Spec : [2026-12-05-sync](2026-12-05-sync/).
- **6.7 Synchro automatique** ✅ — au démarrage, au retour du réseau, et après modification (temporisée). Spec : [2026-12-07-auto-sync](2026-12-07-auto-sync/).
- **6.8 État de synchro** ✅ — indicateur « Synchronisé il y a X min » / erreur / hors-ligne. Spec : [2026-12-08-sync-status](2026-12-08-sync-status/).
- **6.9 Purge des tombstones** ✅ — suppression des enregistrements supprimés depuis plus de 90 jours. Spec : [2026-12-09-tombstone-purge](2026-12-09-tombstone-purge/).

## Étape 7 — Confort d'usage

- **7.1 Recherche** ✅ — recherche texte dans les notes, personnes, catégories, montants. Spec : [2026-12-10-search](2026-12-10-search/).
- **7.2 Rappels d'échéance** ✅ — notifications locales 3 jours avant et le jour de l'échéance d'une dette/créance. Spec : [2026-12-11-due-reminders](2026-12-11-due-reminders/).
- **7.3 Export CSV** ✅ — export des transactions, dettes et remboursements en CSV (format Excel français), partage via le système. Spec : [2026-12-12-csv-export](2026-12-12-csv-export/).
- **7.4 Multi-devises** ✅ — les graphiques de l’Accueil s’affichent dans une devise choisie, sans conversion ni addition entre devises. Spec : [2026-12-13-multi-currency](2026-12-13-multi-currency/).
- **7.5 Verrouillage** ✅ — code ou biométrie à l'ouverture (optionnel), via l'écran de verrouillage d'Android. Spec : [2026-12-14-app-lock](2026-12-14-app-lock/).
- **7.6 Thème sombre** — et respect du réglage système.
- **7.7 Autres opérateurs et pays Mobile Money** — Wave, MTN MoMo, Orange et Moov hors Burkina ; un parseur par opérateur et pays, branché sur le point d'entrée, à faire quand des SMS réels sont disponibles.

## Étape 8 — Publication

- **8.1 Politique de confidentialité** — page publique expliquant le stockage dans le Drive de l'utilisateur et le traitement local des SMS Mobile Money.
- **8.2 Déclaration des permissions SMS** — formulaire Play Console (exception « gestion de l'argent basée sur les SMS »), vidéo de démonstration.
- **8.3 Écran de consentement OAuth** — vérification Google de l'application.
- **8.4 Identité visuelle** — icône, écran de démarrage, captures d'écran des stores.
- **8.5 Bêta fermée** — Google Play (test interne) et TestFlight.
- **8.6 Publication** — mise en ligne sur le Play Store et l'App Store.
