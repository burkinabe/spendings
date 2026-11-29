# Étape 1.5 — Modifier / supprimer : exigences

Branche : `feat/edit-transaction` · Roadmap : étape 1.5 · Date : 2026-11-29

## Contexte

Les étapes 1.2 à 1.4 permettent de saisir des dépenses et des revenus et de
les voir groupés par jour. Pour l'instant, une erreur de saisie ne peut pas
être corrigée. La mission demande de pouvoir **modifier** et **supprimer**
une transaction.

La suppression est **logique** (`deletedAt`, *tombstone*), comme l'impose la
stack : à la synchronisation (étape 6), une ligne supprimée doit l'emporter
sur sa version plus ancienne d'un autre appareil. Toute modification met à
jour `updatedAt` pour la même raison (*last-writer-wins*).

Le formulaire générique de l'étape 1.4 a été conçu pour servir aussi à la
modification.

Les tests d'écran ont un défaut connu depuis l'étape 1.2 : quand l'un
échoue, les suivants du même fichier restent bloqués plusieurs minutes.
Cette étape ajoute beaucoup de tests d'écran ; on corrige donc ce défaut en
premier.

## Périmètre

### Inclus

1. Corriger le blocage des tests d'écran après un échec.
2. **Modifier** : toucher une ligne de la liste ouvre le formulaire
   pré-rempli ; type, montant, catégorie, date et note sont modifiables.
3. **Supprimer** :
   - en glissant une ligne vers la gauche ;
   - avec l'icône Supprimer du formulaire de modification.
4. Message « Transaction supprimée » avec l'action **« Annuler »**, qui
   restaure la transaction.
5. Transaction disparue pendant la modification : message « Cette
   transaction n'existe plus », sans la recréer.

### Exclus (phases suivantes)

- Sélection multiple, suppression en lot.
- Corbeille ou historique des suppressions.
- Purge des tombstones → 6.9.
- Résolution de conflits entre appareils → 6.5.
- Modifier ou supprimer une catégorie → 1.7.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Toucher une ligne ouvre `TransactionFormScreen` en **mode modification**, sur la route `/transactions/:id/edit`, empilée sur le navigateur racine. Le titre est « Modifier la dépense » ou « Modifier le revenu ». En modification, le champ montant ne prend **pas** le focus automatiquement. | Réutilise le formulaire de 1.4. Pas de clavier qui recouvre la fiche quand on veut seulement changer la catégorie ou la date. |
| D2 | En modification, le **type reste modifiable**. Le changer efface la catégorie, comme à la saisie (D2 de 1.4). | Une dépense saisie par erreur à la place d'un revenu se corrige sans la supprimer. |
| D3 | Si la catégorie de la transaction n'est plus dans la grille (catégorie supprimée), elle est **conservée** tant que l'utilisateur n'en choisit pas une autre. Elle apparaît alors en tête de la grille, sélectionnée, sous le nom « Catégorie inconnue ». *(Précisé pendant l'implémentation.)* | La modification d'un montant ne doit pas forcer à recatégoriser. |
| D4 | Enregistrer sans aucun changement ferme le formulaire **sans écrire** en base, et donc sans changer `updatedAt`. | Évite des modifications vides qui l'emporteraient à tort à la synchronisation. |
| D5 | Une modification met à jour les champs, `updatedAt` (maintenant) et `deviceId` (cet appareil). Elle ne s'applique qu'à une transaction **active** (`deletedAt` nul). Le message de fin est « Modifications enregistrées ». | Last-writer-wins ; une transaction supprimée ne revient jamais par une modification. |
| D6 | Supprimer = `deletedAt` et `updatedAt` à maintenant, `deviceId` à cet appareil. **Annuler** remet `deletedAt` à nul avec un `updatedAt` plus récent, seulement si la ligne est encore supprimée. | La restauration est une nouvelle modification : elle l'emporte sur la suppression à la synchronisation. |
| D7 | Glisser une ligne vers la **gauche** la supprime aussitôt (`Dismissible`, fond rouge avec icône corbeille), **sans confirmation**. L'icône Supprimer du formulaire fait de même et ferme le formulaire. | « Annuler » rend l'action sans risque ; une confirmation ralentirait chaque suppression. |
| D8 | Le message « Transaction supprimée » avec l'action « Annuler » s'affiche dans le `ScaffoldMessenger` de l'onglet Transactions (D7 de 1.2), pendant **5 secondes**. Une nouvelle suppression remplace le message précédent. La suppression précédente reste alors définitive pour l'interface. | Un seul message à la fois ; l'utilisateur annule la dernière action, ce qu'il attend. |
| D9 | La ligne glissée **disparaît dès le geste**, sans attendre la réémission de la liste : l'écran masque son `id` jusqu'à ce que la liste ne la contienne plus, ou jusqu'à « Annuler ». | Un `Dismissible` glissé doit quitter l'arbre immédiatement, sinon Flutter lève une erreur. |
| D10 | Le formulaire se ferme avec un **résultat typé** (ajoutée, modifiée, supprimée avec son `id`, disparue) ; l'onglet Transactions affiche le message correspondant. | Un seul endroit affiche les messages, avec l'action « Annuler » quand il faut. |
| D11 | Transaction **disparue** (supprimée ailleurs, ou `id` inconnu dans l'URL). Au moment d'enregistrer ou de supprimer, le formulaire se ferme et la liste affiche « Cette transaction n'existe plus ». **À l'ouverture**, le formulaire affiche ce message à la place des champs, sans action. Rien n'est recréé. *(Modifié pendant l'implémentation : un lien direct n'a pas de liste pour afficher le message.)* | Cas minimal, testé automatiquement ; les vrais conflits viendront avec la synchronisation (6.5). |
| D12 | Blocage des tests d'écran : en trouver la cause et la corriger, pour qu'un test qui échoue ne bloque plus les suivants. | Les nombreux tests d'écran de cette étape doivent échouer vite et clairement. |

## Contraintes héritées (mission et stack)

- Hors-ligne, aucune donnée ne quitte l'appareil.
- Suppression logique uniquement : jamais de `DELETE` sur une transaction
  saisie (les données de démo, effacées par un outil de débogage, restent
  l'exception de l'étape 1.3).
- Jamais de `double` pour un montant.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN).
- Pas de migration : `deletedAt` existe depuis le schéma v3.

## Notes d'implémentation

- **Blocage des tests d'écran (D12).** Cause : après un test en échec,
  l'arbre de widgets est encore monté quand les `tearDown` s'exécutent. Les
  flux Drift de l'écran restent abonnés, et `db.close()` attend des requêtes
  que l'horloge simulée de `testWidgets` ne fait plus avancer. La fermeture
  n'aboutissait qu'au délai global du test (environ 5 minutes), pour chaque
  test suivant. Correctif : `closeAfterUnmount` (`test/helpers.dart`)
  démonte l'application avant de fermer la base. Vérifié avec un échec
  volontaire dans le test du formulaire : les 3 tests suivants passent
  désormais dans la même seconde, au lieu de rester bloqués 5 minutes.
