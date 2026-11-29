# Étape 1.7 — Gérer les catégories : exigences

Branche : `feat/manage-categories` · Roadmap : étape 1.7 · Date : 2026-11-29

## Contexte

Les catégories par défaut (étape 1.1) sont pré-remplies et visibles en
lecture seule dans Réglages › Catégories. Les transactions s'y rattachent
(étapes 1.2 à 1.6). Pour que le suivi colle à la vie réelle (« Tontine »,
« Carburant moto », « Transfert famille »…), l'utilisateur doit pouvoir créer
ses propres catégories, renommer ou recolorer les existantes, et ranger
celles qu'il n'utilise plus **sans perdre l'historique**.

Aujourd'hui, seule la suppression logique existe (`deletedAt`) : une
transaction dont la catégorie est supprimée s'affiche « Catégorie inconnue ».
L'archivage doit éviter cela.

## Périmètre

### Inclus

1. **Créer** une catégorie : nom, type (dépense ou revenu), icône, couleur.
2. **Modifier** une catégorie, par défaut ou personnelle : nom, icône,
   couleur. Le type est fixé après la création.
3. **Archiver** une catégorie : elle disparaît du formulaire de transaction
   et des filtres, mais ses transactions gardent nom, icône et couleur.
4. **Restaurer** une catégorie archivée.
5. Écran Réglages › Catégories : sections Dépenses, Revenus et Archivées,
   bouton « + » pour créer, toucher une ligne pour modifier.
6. Registre d'icônes étendu (≈ 30 icônes) et palette fixe de 12 couleurs.

### Exclus (phases suivantes)

- Réordonner les catégories (glisser-déposer).
- Supprimer définitivement une catégorie.
- Fusionner deux catégories, déplacer les transactions de l'une vers l'autre.
- Couleur libre (sélecteur RVB), icônes importées.
- Sous-catégories.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Nouvelle colonne **`archived_at`** (horodatage UTC, nullable) sur `categories` ; `null` = active. Migration **v3 → v4**, sans perte de données. Archiver ou restaurer met à jour `updated_at` (*last-writer-wins*). `deleted_at` reste réservé à la suppression (non proposée ici). | Archiver ≠ supprimer : l'historique garde sa catégorie, et l'état se synchronise comme le reste de l'enregistrement. |
| D2 | Les catégories **actives** (ni archivées ni supprimées) sont les seules proposées dans le formulaire de transaction et la feuille des filtres. La liste des transactions affiche toujours la catégorie d'une transaction, archivée ou non. | Ranger une catégorie ne doit rien changer à l'historique. |
| D3 | Modifier une transaction dont la catégorie est archivée : le formulaire affiche cette catégorie (nom, icône, couleur, mention « archivée ») comme choix sélectionné, en tête de la liste. On peut la garder ou en choisir une active. « Catégorie inconnue » reste pour une catégorie vraiment absente ou supprimée. | Enregistrer une autre modification (montant, note) ne force pas à changer de catégorie. |
| D4 | Une catégorie archivée déjà cochée dans le filtre de la liste y reste jusqu'à ce que l'utilisateur change ou efface le filtre (la puce affiche alors son nom). | Les filtres sont en mémoire et courts ; pas de nettoyage implicite. |
| D5 | Écran **Réglages › Catégories** : sections Dépenses, Revenus, puis **Archivées** (masquée si vide, catégories grisées avec un bouton « Restaurer »). Un bouton flottant « + » ouvre la création. Toucher une ligne ouvre la modification. | Tout au même endroit ; on retrouve ce qu'on a rangé. |
| D6 | **Formulaire plein écran** (au-dessus des onglets, comme celui des transactions) : routes `/settings/categories/new` (`?type=income` possible) et `/settings/categories/:id/edit`. Champs : nom, type (`SegmentedButton`, seulement à la création ; affiché en lecture seule ensuite), grille d'icônes, palette de couleurs, et un **aperçu** de la pastille avec le nom. | Même logique que la saisie de transaction ; l'aperçu montre le résultat avant d'enregistrer. |
| D7 | **Nom** : obligatoire, espaces retirés aux extrémités, 1 à 50 caractères. Refusé s'il existe déjà, **sans tenir compte de la casse**, parmi les catégories non supprimées du **même type** (actives ou archivées), en comparant aux noms affichés (noms traduits pour les catégories par défaut). Message : « Une catégorie porte déjà ce nom ». | Évite deux « Transport » dans la même liste ; le même nom en dépense et en revenu reste permis. |
| D8 | Catégories **par défaut** : renommables, icône et couleur modifiables, archivables. Si le nom saisi est égal au nom traduit d'origine, on garde `name = null` pour qu'il suive la langue de l'appareil. | L'utilisateur décide de toutes ses catégories ; la traduction reste automatique tant qu'il ne la remplace pas. |
| D9 | **Icônes** : le registre `CategoryIcons` passe à ≈ 30 icônes courantes ; les clés existantes ne changent pas. Une clé inconnue (venue d'une version plus récente) s'affiche avec l'icône de repli. **Couleurs** : palette fixe de 12 couleurs, toutes lisibles avec une icône blanche (contraste ≥ 3:1). Si la couleur actuelle n'est pas dans la palette, elle apparaît comme premier choix. | Choix rapide et lisible ; rien ne casse pour les données existantes ou synchronisées. |
| D10 | Nouvelle catégorie : UUID v4, `key = null`, `sort_order` = plus grand ordre du type + 1 (elle arrive en fin de liste). | Pas de réordonnancement dans cette étape ; ordre stable. |
| D11 | Archiver se fait depuis le formulaire (icône « Archiver » dans la barre), sans confirmation, avec un message « « X » archivée » et une action « Annuler » pendant 5 s. Restaurer se fait depuis la section Archivées, ou depuis le formulaire d'une catégorie archivée. | Geste réversible, même logique que la suppression d'une transaction (étape 1.5). |
| D12 | Retour du formulaire : message « Catégorie créée » ou « Catégorie modifiée » sur l'écran des catégories. Enregistrer sans aucun changement ferme le formulaire sans rien écrire. Une catégorie introuvable à l'ouverture (lien périmé) affiche un état vide « Cette catégorie n'existe plus ». | Même comportement que le formulaire de transaction. |

## Contraintes héritées (mission et stack)

- Hors-ligne, aucune donnée ne quitte l'appareil.
- Toute table synchronisée garde `SyncColumns` ; on ne supprime jamais une
  ligne synchronisée.
- Migration Drift avec schéma exporté (`drift_schema_v4.json`) et test de
  migration.
- Pas de clé étrangère SQL entre tables synchronisées.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN).
- Le pré-remplissage des catégories par défaut (`beforeOpen`,
  `INSERT OR IGNORE`) ne doit jamais écraser une modification ni
  désarchiver une catégorie.

## Notes d'implémentation

- `CategoryRepository.update` renvoie `false` seulement si la catégorie a
  disparu ; c'est le formulaire qui détecte « aucun changement » (comme
  pour les transactions).
- Dans le formulaire de transaction, la catégorie archivée s'affiche
  « Transport (archivée) » ; une fois une autre catégorie choisie, elle
  disparaît de la grille (on ne peut pas la re-choisir).
- Après « Restaurer » depuis le formulaire, le message est
  « « X » restaurée » (pas d'« Annuler » : archiver de nouveau suffit).
- L'export du schéma v4 (`make-migrations`) est retombé sur une analyse
  statique (les tables importent du code Flutter) : la ligne `default_dart`
  de `transactions.source` a été remise à sa forme v3 dans
  `drift_schema_v4.json`, avant tout commit. Procédure notée dans
  `docs/database.md`.

