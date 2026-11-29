# Étape 1.5 — Modifier / supprimer : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Tests d'écran qui ne bloquent plus (D12)

1.1. Reproduire : ajouter temporairement une assertion fausse dans un test
     d'écran et mesurer le temps des tests suivants du même fichier.
1.2. Trouver la cause (base en mémoire, flux Drift, minuteries ou
     `ProviderScope` laissés ouverts après l'échec).
1.3. Corriger dans `test/helpers.dart` ou dans le code concerné.
1.4. Vérifier : le test faux échoue, les suivants passent en quelques
     secondes. Retirer l'assertion fausse.
1.5. Noter la cause et le correctif dans ce dossier.

## 2. Repository

2.1. `watchById(id)` ou `findById(id)` : la transaction active, ou `null`.
2.2. `updateTransaction(Transaction)` : met à jour les champs, `updatedAt` et
     `deviceId` d'une transaction active ; signale si elle n'existe plus
     (D5, D11).
2.3. `delete(id)` : suppression logique (D6) ; signale si elle n'existe
     plus.
2.4. `restore(id)` : annule une suppression avec un `updatedAt` plus récent,
     seulement si la ligne est encore supprimée (D6).
2.5. Tests sur base en mémoire : modification et `updatedAt` ; modification
     refusée sur une ligne supprimée ; suppression logique (la ligne
     reste en base) ; restauration ; la liste et les totaux du jour
     réagissent à chaque opération.

## 3. Formulaire en mode modification

3.1. `TransactionFormScreen(transactionId: …)` : charge la transaction,
     pré-remplit type, montant, catégorie, date et note ; pas de focus
     automatique (D1).
3.2. Titres « Modifier la dépense » / « Modifier le revenu » ; icône
     Supprimer dans la barre de titre.
3.3. Catégorie absente de la grille conservée, avec la mention
     « Catégorie inconnue » (D3).
3.4. Enregistrer sans changement : fermer sans écrire (D4).
3.5. Résultat typé à la fermeture (D10) ; transaction disparue à
     l'ouverture, à l'enregistrement ou à la suppression (D11).
3.6. Route `/transactions/:id/edit` sur le navigateur racine.
3.7. Textes FR/EN.
3.8. Tests de widget : pré-remplissage ; modification enregistrée et
     visible dans la liste ; changement de type ; aucun changement → pas
     d'écriture ; catégorie inconnue conservée ; suppression depuis le
     formulaire ; transaction disparue ; anglais.

## 4. Liste : toucher, glisser, annuler

4.1. Toucher une ligne ouvre la modification.
4.2. `Dismissible` vers la gauche, fond rouge et icône corbeille (D7) ;
     masquage immédiat de l'`id` (D9).
4.3. Messages selon le résultat du formulaire : « Modifications
     enregistrées », « Transaction supprimée » + « Annuler » (5 s, D8),
     « Cette transaction n'existe plus ».
4.4. « Annuler » appelle `restore(id)` ; la ligne réapparaît à sa place.
4.5. Tests de widget : glisser supprime et met à jour le total du jour ;
     « Annuler » restaure ; deux suppressions de suite ; suppression depuis
     le formulaire puis « Annuler » ; toucher ouvre le bon formulaire.

## 5. Finalisation

5.1. Mettre à jour `docs/database.md` (modification, suppression logique,
     restauration).
5.2. Cocher l'étape 1.5 dans `specs/roadmap.md`.
5.3. Dérouler [validation.md](validation.md), puis fusionner dans `main`.
