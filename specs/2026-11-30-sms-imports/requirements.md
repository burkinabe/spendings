# Étape 4.4 — Table `sms_imports` et dédoublonnage : exigences

Branche : `feat/sms-imports` · Roadmap : étape 4.4 · Date : 2026-11-30

## Contexte

Les étapes 4.2 et 4.3 savent lire un SMS Orange Money ou Moov Money
(`parseMobileMoneySms`). Il faut maintenant **garder** ce qui a été
détecté, en attendant que l'utilisateur le valide (4.5), **sans jamais
proposer deux fois la même opération** : un même SMS peut arriver deux
fois, être relu à l'import ponctuel (4.8), ou concerner une transaction
déjà enregistrée et restaurée depuis Drive.

La tech-stack prévoit pour cela une table **`sms_imports`**, purement
locale (jamais synchronisée), où le texte brut ne reste que le temps de la
validation.

Cette étape livre la **table**, sa **migration** et un **dépôt** qui
importe un SMS (lecture, dédoublonnage, stockage) et enregistre la
décision de l'utilisateur. Aucun écran : la boîte « À valider » vient en
4.5.

## Périmètre

### Inclus

1. Table `sms_imports` (migration v8 → v9, schéma v9 exporté).
2. Modèle `SmsImport` et statut `pending` / `accepted` / `ignored`.
3. `SmsImportRepository` : importer un SMS, lister et compter les
   propositions en attente, marquer acceptée ou ignorée.
4. Dédoublonnage par référence opérateur, sinon par empreinte, et contre
   les transactions SMS déjà enregistrées.
5. Provider Riverpod du dépôt ; `docs/database.md` à jour.

### Exclus (phases suivantes)

- Boîte « À valider », création de la transaction et des frais,
  catégorie suggérée → 4.5.
- Permissions, canal natif, réception en temps réel, import ponctuel →
  4.6–4.8 (ils appelleront `importSms`).
- Relecture des propositions en attente avec une nouvelle version de
  parseur : le texte brut le permettra plus tard, rien n'est fait ici.
- Annuler une décision (revenir à `pending`) : décidé en 4.5 si besoin.
- Aucun écran, aucun texte ARB, aucune dépendance ajoutée.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Fichiers : table `lib/data/database/tables/sms_imports.dart` ; modèle `lib/features/mobile_money/domain/sms_import.dart` ; dépôt `lib/features/mobile_money/data/sms_import_repository.dart` et son provider. | Même organisation que les autres fonctionnalités. |
| D2 | Table **locale**, sans `SyncColumns` : `id` (UUID), `mobile_operator`, `country`, `kind`, `direction` (énumérations de 4.2 en texte), `amount_minor` (> 0), `fees_minor` (≥ 0), `currency` (3 lettres), `counterparty` (facultatif, 1 à 100), `reference` (facultative, 1 à 100), `dedup_key` (**unique**), `occurred_at` et `received_at` (instants UTC, ISO-8601), `sender`, `raw_body` (facultatif, au plus 2 000 caractères), `parser_version`, `status` (`pending` / `accepted` / `ignored`), `transaction_id` (facultatif, sans clé étrangère), `created_at`, `decided_at` (facultatif). Index `(status, occurred_at)`. | Champs de la tech-stack + ce qu'il faut pour dédoublonner et pour 4.5 ; `occurred_at` garde l'heure (la transaction n'aura que le jour). |
| D3 | Clé de dédoublonnage (`dedup_key`) : `<opérateur>\|ref\|<RÉFÉRENCE en majuscules>` si le SMS a une référence ; sinon empreinte `<opérateur>\|fp\|<montant>\|<occurred_at à la minute>\|<contrepartie en minuscules, espaces réduits>`. Unicité garantie en SQL (index unique). | Référence opérateur d'abord, empreinte sinon (tech-stack) ; les deux parseurs actuels exigent une référence, l'empreinte sert aux opérateurs futurs. |
| D4 | `importSms({sender, body, receivedAt})` : passe par `parseMobileMoneySms` ; renvoie `SmsImportResult` : `imported` (nouvelle ligne `pending`), `duplicate` (clé déjà présente, **quel que soit son statut**, ou référence déjà portée par une transaction `source = sms`, même supprimée), `unrecognised` (expéditeur inconnu, SMS non reconnu ou texte de plus de 2 000 caractères). Un SMS non reconnu n'est **jamais** stocké. Idempotent : appeler deux fois avec le même SMS donne `imported` puis `duplicate`. | Rien d'inutile en base ; une transaction restaurée depuis Drive (sans sa ligne `sms_imports`) n'est pas reproposée ; une transaction supprimée par l'utilisateur non plus. |
| D5 | Texte brut : stocké tant que la ligne est `pending` ; **effacé** (`raw_body = NULL`) dès qu'elle passe `accepted` ou `ignored`. | Le texte ne reste que le temps de la validation (mission, tech-stack). |
| D6 | Décisions : `markAccepted(id, transactionId)` et `markIgnored(id)` ; seulement depuis `pending` (sinon erreur), renseignent `decided_at`. La création de la transaction appartient à 4.5. | Transitions simples et sûres ; une proposition n'est décidée qu'une fois. |
| D7 | Lecture : `watchPending()` (plus récentes d'abord : `occurred_at DESC, id DESC`) et `watchPendingCount()` (pour un futur badge). | Ce dont 4.5 a besoin. |
| D8 | Conservation : les lignes `accepted` et `ignored` sont **gardées sans limite**, sans texte brut. | Le dédoublonnage marche toujours, y compris à l'import ponctuel des anciens SMS (4.8). |
| D9 | Jamais synchronisée : l'export Drive (6.2) devra exclure `sms_imports` ; noté dans `docs/database.md`. | Les SMS ne quittent jamais le téléphone. |
| D10 | Migration **v8 → v9** : création de la table et de ses index, rien d'autre ; schéma v9 exporté (`make-migrations`) ; test de migration depuis le schéma v8 réel avec des données. | Règle du projet pour toute évolution du schéma. |

## Contraintes héritées (mission et stack)

- Les SMS ne quittent jamais le téléphone ; seuls les SMS des expéditeurs
  Mobile Money reconnus sont analysés ; le texte brut est effacé après la
  décision.
- Une transaction détectée n'est jamais enregistrée sans validation
  explicite : cette étape ne crée aucune transaction.
- Montants en unités mineures entières, jamais de `double`.
- Migration testée (Drift `make-migrations`, `docs/database.md`).

## Ajustements pendant l'implémentation

- **D2 / D4** : précisions de limites, non prévues par la spec. Expéditeur
  gardé sans espaces autour, 1 à 100 caractères (vide ou plus long →
  `unrecognised`, il ne peut de toute façon pas être reconnu) ; référence
  de plus de 100 caractères → `unrecognised` (elle ne tiendrait pas dans
  `transactions.external_ref`) ; contrepartie de plus de 100 caractères
  tronquée à 100.
- **D2** : la contrainte `UNIQUE` de `dedup_key` crée l'index unique
  automatique de SQLite (`sqlite_autoindex_sms_imports_*`) ; il n'est pas
  nommé dans le schéma.
