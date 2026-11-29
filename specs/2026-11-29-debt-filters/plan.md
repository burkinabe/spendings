# Étape 2.8 — Filtres des dettes : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Tri et masquage (domaine)

1.1. `enum DebtSort { recent, dueDate }` avec son nom stocké.
1.2. Fonction pure `arrangeDebts(entries, {sort, showSettled, today})` :
     masque les soldées si besoin (D1), trie selon D3 (en retard, à venir,
     sans échéance, soldées ; à égalité ordre « Plus récentes »).
1.3. Tests unitaires : masquage ; ordre « Plus récentes » inchangé ;
     ordre par échéance avec chaque groupe ; échéance aujourd'hui (pas en
     retard) et hier (en retard) ; égalités ; soldées en dernier ; liste
     vide.

## 2. Réglages mémorisés

2.1. `SettingsRepository` : `watchDebtsShowSettled` /
     `setDebtsShowSettled`, `watchDebtsSort` / `setDebtsSort` (clés de D5,
     valeurs absentes ou inconnues → défauts).
2.2. Providers `debtsShowSettledProvider`, `debtsSortProvider` ;
     `debtsByDirectionProvider` applique `arrangeDebts` (D4).
2.3. Tests : défauts, écriture et lecture, valeur inconnue, mise à jour
     en direct des listes.

## 3. Interface des listes

3.1. Puce « Afficher les soldées » en tête de chaque onglet (D1).
3.2. Bouton de tri dans la barre de l'onglet Dettes, menu à deux choix
     cochés (D3).
3.3. Carte de total : nombre des dettes affichées, totaux inchangés (D2).
3.4. État vide « tout est soldé » avec « Afficher les soldées » (D6).

## 4. Textes et tests d'écran

4.1. Textes FR/EN (puce, menu de tri, états vides).
4.2. Tests de widget : soldées masquées par défaut puis affichées ; choix
     gardé après redémarrage de l'app ; tri par échéance dans les deux
     onglets ; dette soldée depuis son détail qui disparaît, « Annuler »
     qui la ramène (D7) ; état vide « tout est soldé » ; détail d'une
     personne non filtré (D8) ; anglais.
4.3. Adapter les tests existants qui comptent sur les soldées visibles.

## 5. Finalisation

5.1. Documenter les clés `app_meta` dans `docs/database.md`.
5.2. Cocher l'étape 2.8 dans `specs/roadmap.md` avec le lien vers ce
     dossier.
5.3. Pousser la branche, ouvrir la pull request, dérouler
     [validation.md](validation.md), puis fusionner dans `main`.
