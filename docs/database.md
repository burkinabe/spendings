# Base de données locale (Drift)

La base SQLite locale est la source de vérité de l'interface. Code : `lib/data/database/`.

## Règles

- Chaque table synchronisée avec Google Drive utilise le mixin `SyncColumns`
  (`id` UUID, `updatedAt`, `deletedAt`, `deviceId`). On ne supprime jamais une
  ligne synchronisée : on remplit `deletedAt`.
- Les montants sont des entiers en unités mineures + un code devise (voir `Money`).
- Les horodatages (`updatedAt`…) sont stockés en texte ISO-8601 (`build.yaml`), en UTC.
- Un **jour civil** (date d'une transaction) est stocké en texte `YYYY-MM-DD`
  via `LocalDate`, sans heure ni fuseau : il ne change pas de jour selon le
  fuseau de l'appareil qui le lit.
- Les références entre tables synchronisées (`transactions.category_id`) n'ont
  **pas de clé étrangère SQL** : à la synchronisation, les enregistrements
  arrivent dans n'importe quel ordre.
- `app_meta` contient les valeurs propres à l'appareil, jamais synchronisées.
- `sms_imports` est **purement locale** (pas de `SyncColumns`) : l'export
  vers Drive (étape 6.2) doit l'exclure. Les SMS ne quittent jamais le
  téléphone.

## Tables

| Table | Version | Synchronisée | Rôle |
|---|---|---|---|
| `app_meta` | v1 | non | Valeurs propres à l'appareil : `device_id`, `default_currency` (code ISO de la devise par défaut, XOF si absent ou inconnu), `debts_show_settled` (`true` / `false`, dettes soldées affichées dans les listes ; masquées si absent ou inconnu), `debts_sort` (`recent` / `due_date`, tri des listes de dettes ; `recent` si absent ou inconnu) |
| `categories` | v2, `archived_at` en v4 | oui | Catégories de dépenses et de revenus ; `archived_at` non nul = archivée (plus proposée à la saisie, gardée par ses transactions) |
| `transactions` | v3, index `external_ref` en v8 | oui | Dépenses et revenus : montant positif (`amount_minor > 0`, le sens vient de `type`), devise, jour, catégorie, note, `source` (`manual` par défaut, `sms` pour une transaction importée d'un SMS Mobile Money), `external_ref` (référence de l'opérateur, seulement avec `sms`, 1 à 100 caractères, vérifiée par l'application ; jamais modifiée). Index `(deleted_at, date)` et index non unique `(external_ref)` : l'unicité des références relève du dédoublonnage (étape 4.4) |
| `people` | v5 | oui | Personnes des dettes et créances : `name` (1 à 50), `phone` facultatif (tel que saisi). Solde net par personne calculé à partir des restes des dettes, par devise, jamais stocké (étape 2.7) |
| `debts` | v6 | oui | Dettes et créances : `direction` (`i_owe` / `owed_to_me`), `person_id` (sans clé étrangère), montant positif (`amount_minor > 0`) et devise, `date`, `due_date` facultative (≥ `date`, vérifiée par l'application), note ; index `(deleted_at, date)`. Statut jamais stocké |
| `repayments` | v7 | oui | Remboursements d'une dette : `debt_id` (sans clé étrangère), montant positif dans la devise de la dette, `date`, note ; index `(debt_id, deleted_at)`. Le reste à payer d'une dette = montant − somme des remboursements non supprimés (calculé, jamais stocké) |
| `sms_imports` | v9 | **non** | Opérations Mobile Money détectées dans les SMS (étape 4.4) : opérateur, pays, nature, sens, `amount_minor > 0`, `fees_minor ≥ 0`, devise, contrepartie et référence facultatives (1 à 100), `occurred_at` et `received_at` (instants UTC), expéditeur, `parser_version`, `status` (`pending` / `accepted` / `ignored`), `transaction_id` (sans clé étrangère), `created_at`, `decided_at`. `raw_body` (≤ 2 000) n'existe que tant que la ligne est `pending`, effacé à la décision. `dedup_key` **unique** : `<opérateur>\|ref\|<RÉFÉRENCE>`, sinon empreinte `<opérateur>\|fp\|<montant><devise>\|<minute UTC>\|<contrepartie normalisée>`. Lignes décidées gardées sans limite (dédoublonnage). Index `(status, occurred_at)` |

## Requêtes de la liste des transactions

- **Ordre total** : `date DESC, updated_at DESC, id DESC`. L'`id` départage
  deux lignes identiques sur les autres colonnes ; sans lui, la pagination
  par limite croissante pourrait sauter ou répéter une ligne.
- **Pagination** : une seule requête réactive dont la `LIMIT` grandit de 100
  en 100 (`TransactionRepository.watchPage`).
- **Totaux du jour** : calculés en SQL (`SUM` signé, `GROUP BY date, currency`)
  sur les jours chargés (`watchDailyTotals`), jamais à partir des seules
  lignes chargées : une page peut couper une journée.

## Filtres de la liste

`TransactionFilter` (mois, type, catégories) s'applique **en SQL** dans les
trois requêtes de la liste : `watchPage`, `watchDailyTotals` et
`watchSummary`. Conditions ajoutées à `deleted_at IS NULL` :

- mois : `date BETWEEN 'AAAA-MM-01' AND 'AAAA-MM-<dernier jour>'` (l'index
  `(deleted_at, date)` sert ici aussi) ;
- type : `type = ?` ;
- catégories : `category_id IN (?, …)`.

`watchSummary` renvoie, pour chaque devise, la somme des revenus et celle
des dépenses (en unités mineures entières) de **toutes** les transactions
filtrées, pas seulement de la page chargée.

## Modifier, supprimer, restaurer

`TransactionRepository` (`lib/features/transactions/data/transaction_repository.dart`) :

- `updateTransaction` et `delete` ne touchent qu'une transaction **active**
  (`deleted_at IS NULL`) et renvoient `false` sinon ;
- `delete` est une suppression **logique** : `deleted_at` et `updated_at` à
  maintenant, la ligne reste en base (*tombstone*) ;
- `restore` remet `deleted_at` à nul, seulement sur une ligne supprimée ;
- chaque écriture met `device_id` à cet appareil et garantit un
  `updated_at` **strictement plus récent** que le précédent (+1 ms si
  l'horloge n'a pas avancé), pour que la dernière action l'emporte à la
  synchronisation (*last-writer-wins*).

Aucun `DELETE` SQL sur une transaction, sauf pour les données de démo.

## Données de démo (débogage)

`DemoDataService` (`lib/features/settings/data/demo_data.dart`) génère des
dépenses et des revenus fictifs, uniquement depuis Réglages → Développement
dans un build de débogage. IDs UUID v5 dérivés de `demo:<n>` (dépenses) et
`demo-income:<n>` (revenus) : la génération est idempotente et la suppression
(définitive) ne touche que ces lignes.

Les revenus sont tirés d'un générateur aléatoire séparé : le tirage des
dépenses ne change jamais, et une base qui contient déjà les dépenses de démo
ne reçoit que les revenus à la génération suivante.

## Données pré-remplies

Les catégories par défaut (`lib/features/categories/data/default_categories.dart`)
sont insérées dans `beforeOpen`, à **chaque ouverture**, après les migrations :

- `INSERT OR IGNORE` sur un id **déterministe** (UUID v5 de la clé) : idempotent,
  mêmes IDs sur tous les appareils, jamais de doublon à la synchronisation ;
- une catégorie renommée garde son nom, une catégorie archivée reste
  archivée, une catégorie supprimée (tombstone) n'est jamais recréée ;
- `updatedAt` = 2000-01-01Z et `deviceId` = `seed` : toute vraie modification
  l'emporte au *last-writer-wins*.

Ne jamais pré-remplir dans une étape de migration (`fromXToY`) : ce code
s'exécute avec les classes de tables **actuelles** et casserait dès qu'une
version suivante modifie la table. Pour livrer une nouvelle catégorie par
défaut, il suffit de l'ajouter **à la fin** de la liste (avec une nouvelle
clé), pour ne changer l'ordre d'aucune catégorie existante : c'est ainsi
qu'est arrivée « Frais Mobile Money » (`mobile_money_fees`, étape 4.1).

## Générer le code

```powershell
dart run build_runner build
```

## Changer le schéma

1. Modifier ou ajouter les tables (et les déclarer dans `@DriftDatabase`).
2. Incrémenter `schemaVersion` dans `app_database.dart`.
3. Régénérer le code, puis exporter le schéma et les aides de migration :

   ```powershell
   dart run build_runner build
   ```

   ```powershell
   dart run drift_dev make-migrations
   ```

   Cela ajoute `drift_schemas/app_database/drift_schema_vN.json`, crée
   `lib/data/database/app_database.steps.dart` et des tests de migration dans
   `test/drift/app_database/`.
4. Écrire l'étape dans `migration` :

   ```dart
   onUpgrade: stepByStep(
     from1To2: (m, schema) async {
       await m.createTable(schema.transactions);
     },
   ),
   ```

5. Compléter les tests générés (données avant/après) et lancer `flutter test`.

**Export en analyse statique.** `make-migrations` affiche « Dart library
'dart:ui' is not available » : les tables importent du code qui dépend de
Flutter, et l'export retombe sur une analyse statique, qui recopie les
expressions Dart telles quelles. Les valeurs par défaut des colonnes
doivent donc être des **littéraux** (`const Constant('manual')`), jamais
une expression comme `Constant(TransactionSource.manual.name)`, que le code
généré des tests ne compilerait pas (corrigé à l'étape 4.1).

Les fichiers `drift_schemas/*.json` sont versionnés : ils décrivent chaque
schéma publié et ne doivent pas être modifiés à la main une fois publiés.


## Suppression d'une dette

Supprimer une dette supprime logiquement, dans une transaction, la dette
**et ses remboursements actifs** avec le **même** `deleted_at`. Ce
`deleted_at` est strictement plus récent que le `updated_at` de la dette et
de **tous** ses remboursements (supprimés compris) : il ne peut donc pas se
confondre avec celui d'un remboursement supprimé avant. « Annuler »
restaure la dette et les remboursements de ce `deleted_at`, et eux seuls.

Restaurer un remboursement seul est refusé s'il ferait dépasser le reste à
payer (un autre remboursement a pu être saisi entre-temps).
