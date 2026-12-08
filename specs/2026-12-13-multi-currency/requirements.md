# Étape 7.4 — Multi-devises : exigences

Branche : `feat/multi-currency` · Roadmap : étape 7.4 · Date : 2026-12-13

## Contexte

Chaque transaction et chaque dette porte sa devise, choisie à la saisie
(1.8). L'Accueil traite déjà les devises séparément pour trois blocs : le
résumé du mois (une carte par devise, 3.1), les totaux des dettes (par devise,
3.2) et les soldes par personne (2.7). Mais les deux **graphiques** — la
répartition des dépenses par catégorie (3.3) et l'évolution sur 6 mois (3.4)
— ne montrent que la **devise par défaut** et ajoutent seulement une mention
« Dépenses en EUR non incluses ». Quelqu'un qui dépense surtout en EUR alors
que sa devise par défaut est le XOF voit des graphiques vides.

7.4 rend ces deux graphiques disponibles **dans chaque devise** grâce à un
sélecteur, sans jamais additionner des devises entre elles.

Règles reprises : jamais de `double` pour un montant, jamais d'addition ni
de conversion entre devises ; textes uniquement via les ARB (FR, EN) ; pas de
migration ni de changement du snapshot ; rien du contenu n'est journalisé.

## Périmètre

### Inclus

1. **Sélecteur de devise** au-dessus des deux graphiques (D1).
2. **Devises proposées** : celles qui ont des données sur la fenêtre
   affichée, la devise par défaut d'abord (D2).
3. **Choix en mémoire**, valable pour les deux graphiques (D3).
4. **Répartition par catégorie et évolution** calculées dans la devise
   choisie ; fin de la mention « non incluses » (D4).
5. Titre des graphiques avec le code de la devise quand le sélecteur est
   visible (D5).
6. Textes FR/EN, accessibilité du sélecteur.
7. **Essai réel** sur le Pixel (D7).

### Exclus

- Conversion entre devises, taux de change (saisis ou récupérés), total
  global toutes devises confondues (D6).
- Filtre par devise dans la liste des transactions : toucher une part du
  graphique ouvre la liste filtrée par catégorie, **toutes devises
  confondues** (limite connue, D8).
- Changement des cartes du résumé, des totaux de dettes et des soldes par
  personne : déjà séparés par devise.
- Mémorisation du choix entre deux lancements ; ajout de devises à la
  liste de l'app.

## Décisions

- **D1. Sélecteur.** Une rangée de puces (`ChoiceChip`), une par devise, placée
  entre les cartes du résumé du mois et les graphiques, avec le code de la
  devise comme libellé (XOF, EUR…). Une seule devise est choisie à la fois ;
  elle pilote **les deux** graphiques. La rangée n'apparaît que s'il y a **au
  moins deux** devises à proposer ; sinon l'Accueil est inchangé.
- **D2. Devises proposées.** L'union des devises ayant au moins une dépense
  dans le mois affiché (répartition) ou au moins un mouvement dans les 6 mois
  de la fenêtre (évolution) : comme la fenêtre se termine au mois affiché,
  c'est l'ensemble des devises présentes sur la fenêtre. Ordre : devise par
  défaut d'abord (si présente), puis les autres par code
  (`compareDefaultFirst`).
- **D3. Choix.** Notifier en mémoire, sans réglage ni stockage. Au départ, ou
  si la devise choisie n'est plus proposée (autre mois, autre fenêtre), la
  devise **effective** est la devise par défaut si elle est proposée, sinon
  la première de la liste. Le choix de l'utilisateur est conservé quand il
  change de mois et que la devise reste proposée ; il redevient la devise par
  défaut au lancement suivant.
- **D4. Calcul.** `categoryBreakdown` et `monthlyTrend` reçoivent la devise à
  afficher au lieu de la devise par défaut ; les montants des autres devises
  sont ignorés (jamais additionnés). Les champs `otherCurrencies` et les deux
  mentions « non incluses » disparaissent, avec leurs textes. Un graphique
  sans donnée dans la devise effective reste masqué (D8 de 3.3, D7 de 3.4).
- **D5. Titres.** Quand le sélecteur est visible, les titres deviennent
  « Dépenses par catégorie · EUR » et « Évolution sur 6 mois · EUR » ; sinon
  ils restent inchangés. Les montants des graphiques sont déjà formatés dans
  leur devise.
- **D6. Aucune conversion.** Pas de taux de change, aucun accès réseau, aucun
  total multi-devises : l'utilisateur lit chaque devise séparément.
- **D7. Validation réelle.** Sur le Pixel, avec des données de démonstration
  en au moins deux devises (par exemple XOF et EUR) : vérifier la rangée de
  puces, le changement de devise sur les deux graphiques, la conservation du
  choix en changeant de mois, la devise par défaut au lancement suivant, et
  l'absence de la rangée avec une seule devise.
- **D8. Limite connue.** Toucher une part du graphique ouvre l'onglet
  Transactions filtré sur le mois, le type dépense et les catégories de la
  part, sans filtre de devise : la liste peut contenir des dépenses d'autres
  devises (chacune affiche sa devise).
