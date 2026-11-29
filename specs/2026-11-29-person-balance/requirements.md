# Étape 2.7 — Vue par personne : exigences

Branche : `feat/person-balance` · Roadmap : étape 2.7 · Date : 2026-11-29

## Contexte

Les dettes et créances s'enregistrent (2.2), se listent par sens (2.3), se
remboursent (2.4), ont un statut calculé (2.5) et un détail (2.6). Mais la
question de la mission « Ali me doit 15 000 au total » n'a pas encore de
réponse directe : il faut parcourir les deux onglets et additionner de tête.
Cette étape ajoute le **solde net par personne** (ce qu'on me doit moins ce
que je dois) dans l'écran Personnes et dans un nouvel écran de **détail
d'une personne**.

## Périmètre

### Inclus

1. Calcul pur du **solde net par personne et par devise**, testé.
2. Écran **Personnes** (`/debts/people`) : solde net sur chaque ligne.
3. Écran **détail d'une personne** (`/debts/people/:id`) : solde net,
   dettes et créances de la personne, accès au détail de chaque dette et
   à la modification de la fiche.
4. Textes FR/EN.

### Exclus (phases suivantes)

- Masquer les dettes soldées, trier par échéance → 2.8.
- Résumé global des dettes → 3.2 ; totaux multi-devises du tableau de
  bord → 7.4.
- Créer une dette depuis le détail d'une personne (personne pré-remplie).
- Aucune migration de schéma, aucune nouvelle table.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | **Solde net** d'une personne = Σ restes « on me doit » − Σ restes « je dois », **par devise**. Les devises ne sont jamais additionnées entre elles. | Règle « jamais d'addition entre devises » ; un montant par devise reste exact. |
| D2 | Seules les dettes **non supprimées** comptent, avec leurs remboursements **non supprimés**. Une dette soldée compte pour 0 ; un reste négatif (trop-perçu) est **plafonné à 0** dans le solde. | Le solde reflète ce qui reste vraiment dû ; un trop-perçu n'est pas une nouvelle dette. |
| D3 | Le calcul est une **fonction pure** du domaine (`personBalance`), à partir des `DebtWithPerson` déjà fournis par `debtsProvider` (rien de nouveau en SQL). Résultat : liste de `Money` signés par devise, dans l'ordre de première apparition ; les devises à 0 sont omises. | Testable sans base, réutilise le flux réactif existant ; réutilisable au tableau de bord (3.2). |
| D4 | **Présentation** : par devise, une phrase colorée — « Te doit 15 000 CFA » (vert, couleur des créances), « Tu lui dois 5 000 CFA » (rouge, couleur des dettes) ; « Quitte » (neutre) si toutes les devises sont à 0 ou s'il n'y a aucune dette. Plusieurs devises : une phrase par devise, l'une sous l'autre. | Lisible sans connaître une convention de signe ; couleurs cohérentes avec les listes de 2.3. |
| D5 | **Écran Personnes** : ordre inchangé (par nom) ; le sous-titre de chaque ligne affiche le solde (D4) à la place du téléphone, qui passe au détail. Toucher une ligne ouvre le **détail de la personne** (et non plus directement le formulaire). | Le solde est l'information utile de la liste ; un seul point d'entrée, comme D1 de 2.6. |
| D6 | **Détail d'une personne** (`/debts/people/:id`) : en-tête avec pastille, nom, téléphone s'il existe, solde net (D4, en grand). Puis deux sections « Je dois » et « On me doit » listant ses dettes non supprimées avec la même ligne que les listes de 2.3 (reste, statut), dans le même ordre ; toucher une ligne ouvre le détail de la dette (`/debts/:id`). Section vide masquée ; aucune dette : « Aucune dette avec cette personne. » | Répond à « où en suis-je avec Ali ? » et mène au détail. |
| D7 | Barre du détail : « Modifier » ouvre le formulaire de la personne (2.1) ; la suppression reste dans ce formulaire avec ses règles actuelles (refusée si des dettes existent). Après suppression, retour à l'écran Personnes avec « Personne supprimée » et « Annuler ». | Pas de nouvelle règle de suppression ; comportement de 2.1 conservé. |
| D8 | Le solde et les sections se mettent à jour **en direct** (ajout, remboursement, modification, suppression d'une dette). | Même flux réactif que les listes. |
| D9 | Personne introuvable ou supprimée à l'ouverture du détail : état vide « Cette personne n'existe plus. » | Cohérent avec D10 de 2.6. |

## Contraintes héritées (mission et stack)

- Montants en unités mineures (`Money`), jamais de `double` ; jamais
  d'addition entre devises.
- Statut calculé, jamais stocké ; le solde non plus.
- Pas de migration de schéma ; on ne supprime jamais physiquement une ligne.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN), formats
  de montant localisés.
- Riverpod pour l'état, go_router pour la route ; `/debts/people/:id` est
  déclarée après `new` pour ne pas l'avaler.

## Notes d'implémentation

- « Ordre de première apparition » (D3) suit l'ordre de `debtsProvider`,
  la dette la plus récente d'abord : la devise de la dette la plus récente
  d'une personne s'affiche en premier.
- D4 : « Tu lui dois … » s'affiche dans la couleur du texte, et non en
  rouge. Les listes de 2.3 montrent les dettes « je dois » ainsi, et le
  rouge y est réservé au statut « en retard » : le rouge aurait laissé
  croire à un retard.
- D5 : `PersonTile` garde le téléphone en sous-titre quand aucun solde
  n'est donné (choix de la personne dans le formulaire de dette).
- D7 : le détail relaie au retour le résultat du formulaire
  (`PersonDeleted`, `PersonGone`) ; l'écran Personnes l'affiche comme
  avant, « Annuler » compris.
