# Étape 2.2 — Enregistrer une dette ou une créance : exigences

Branche : `feat/record-debt` · Roadmap : étape 2.2 · Date : 2026-11-29

## Contexte

La mission promet un registre de « ce que je dois » (**dettes**) et de « ce
qu'on me doit » (**créances**), par personne. Les personnes existent depuis
l'étape 2.1. Cette étape permet d'enregistrer une dette ou une créance :
sens, personne, montant, date, échéance facultative.

Les listes « Je dois » / « On me doit » avec le reste à payer arrivent en
2.3, les remboursements en 2.4, le statut en 2.5, la modification et la
suppression en 2.6. Ici, une liste simple dans l'onglet Dettes suffit à
vérifier ce qui est enregistré.

Dans ce document, « dette » désigne indifféremment une dette ou une créance
quand le sens n'importe pas.

## Périmètre

### Inclus

1. Table synchronisée **`debts`**, migration v5 → v6.
2. **Formulaire** plein écran : sens, personne, montant et devise, date,
   échéance facultative, note.
3. Choix de la personne dans une feuille, avec **création sur place**.
4. **Liste simple** dans l'onglet Dettes, la plus récente d'abord.
5. Une personne liée à une dette **ne peut plus être supprimée**.
6. Textes FR/EN.

### Exclus (phases suivantes)

- Listes séparées et reste à payer → 2.3 ; remboursements → 2.4 ;
  statut → 2.5 ; détail, modification et suppression → 2.6 ; solde par
  personne → 2.7 ; filtres → 2.8.
- Création automatique d'une transaction (dépense ou revenu) liée.
- Rappels d'échéance → 7.2.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Table **`debts`** avec `SyncColumns` : `direction` (texte `i_owe` / `owed_to_me`), `person_id` (UUID, sans clé étrangère SQL), `amount_minor` (> 0), `currency` (ISO), `date` et `due_date` (jours civils `YYYY-MM-DD`, échéance facultative), `note` (200 caractères au plus). Index `(deleted_at, date)`. Migration **v5 → v6**. Code dans `lib/features/debts/`. | Modèle de `tech-stack.md` ; mêmes règles que les transactions (montant entier positif, sens dans une colonne à part). |
| D2 | **Onglet Dettes** : liste de toutes les dettes non supprimées, la plus récente d'abord (date, puis dernière modification). Chaque ligne : pastille de la personne (initiales et couleur de 2.1), nom, sens et échéance (« On me doit · échéance 15 déc. 2026 »), montant signé : **+** en vert pour « on me doit », **−** pour « je dois ». Personne absente ou supprimée : « Personne inconnue ». Toucher une ligne ne fait rien (détail en 2.6). | Vérifier d'un coup d'œil ce qui est enregistré ; la 2.3 remplacera cette liste. |
| D3 | Bouton **« + »** (« Nouvelle dette ou créance ») dans l'onglet Dettes ; l'icône « Personnes » de la barre reste. Liste vide : le message actuel, avec « Ajouter une dette ou une créance » et « Personnes ». | Accès direct ; les personnes restent à un geste. |
| D4 | **Formulaire plein écran** (`/debts/new`, au-dessus des onglets) : sens (`SegmentedButton` « Je dois » / « On me doit », « Je dois » par défaut), personne, montant (focus automatique) avec bouton devise, date (aujourd'hui par défaut), échéance (bouton « Ajouter une échéance », effaçable), note. | Même ergonomie que le formulaire de transaction. |
| D5 | **Personne** : un champ qui ouvre une feuille listant les personnes (initiales, nom, téléphone), triée comme l'écran Personnes, avec en tête **« Nouvelle personne »** : le formulaire de 2.1 s'ouvre, et la personne créée est choisie au retour. Personne obligatoire : « Choisissez une personne ». | On note une dette au moment où elle naît, souvent avec quelqu'un de nouveau. |
| D6 | **Montant et devise** : mêmes règles que les transactions (`parseAmount`, maximum, décimales de la devise) ; devise par défaut à l'ouverture, modifiable pour cette dette seulement (feuille de 1.8). | Cohérence ; jamais de `double`. |
| D7 | **Dates** : date ≤ aujourd'hui comme pour les transactions ; échéance facultative, **le jour même ou après** la date, sinon « L'échéance doit être le même jour ou après la date ». | Une échéance avant l'emprunt n'a pas de sens. |
| D8 | Enregistrer ferme le formulaire ; l'onglet Dettes affiche « Dette enregistrée » ou « Créance enregistrée ». | Confirmation claire du sens. |
| D9 | **Personne protégée** : supprimer une personne liée à au moins une dette non supprimée est refusé ; le formulaire de la personne affiche « Impossible de supprimer : cette personne a des dettes ou créances. » et ne supprime rien. | Promesse de D8 en 2.1 ; jamais de dette orpheline par geste de l'utilisateur. |
| D10 | Aucune transaction n'est créée : dettes et dépenses/revenus restent deux registres séparés. | Simple et prévisible ; un lien éventuel viendra plus tard s'il manque. |
| D11 | `PersonAdded` du formulaire de personne porte désormais l'`id` créé (pour D5). | Réutiliser le formulaire de 2.1 tel quel. |

## Contraintes héritées (mission et stack)

- Montants en unités mineures entières ; jamais d'addition entre devises.
- Statut **calculé, jamais stocké** (étape 2.5) : aucune colonne de statut.
- Toute table synchronisée garde `SyncColumns` ; pas de clé étrangère SQL.
- Migration Drift avec schéma exporté et test de migration.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN).

## Notes d'implémentation

- La règle « échéance ≥ date » est vérifiée par le modèle `Debt` (et le
  formulaire), pas par une contrainte SQL : une donnée synchronisée
  invalide ne bloquerait pas la base.
- Le sélecteur de l'échéance commence à la date de la dette ; l'erreur
  n'apparaît donc que si la date est changée après l'échéance.
- Le formulaire de dette réutilise `parseAmount`, les textes de montant,
  de date et de note du formulaire de transaction, et la feuille des
  devises de 1.8.
- Comme en v4 et v5, l'export du schéma v6 est retombé en analyse
  statique : la ligne `default_dart` de `transactions.source` a été remise
  à sa forme habituelle avant tout commit.
