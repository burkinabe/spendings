# Étape 4.5 — Boîte « À valider » : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Dépôt

1.1. ✅ `suggestCategory` (D6) : dernière catégorie acceptée pour la
     contrepartie, sinon par nature, sinon repli.
1.2. ✅ `accept(id, {categoryId})` (D3–D5, D7, D10) : transaction principale
     et frais dans une transaction SQL, puis acceptation ; `markAccepted`
     sans `transactionId` pour un dépôt/retrait sans frais.
1.3. ✅ `undoDecision(id)` (D8) : retour à `pending`, transactions créées
     supprimées logiquement.
1.4. ✅ Tests (base en mémoire, fixtures réelles) : chaque nature ; frais
     créés ou non ; dépôt/retrait ; catégorie suggérée (nature,
     contrepartie connue, catégorie archivée ou supprimée, type) ; aucune
     dépense active ; atomicité ; annulation après validation et après
     refus ; décision sur une proposition non en attente.

## 2. Écran « À valider »

2.1. ✅ Route `/transactions/inbox` ; bouton avec badge dans la barre des
     Transactions (D1).
2.2. ✅ Liste des cartes, état vide, « Voir le SMS » (D2, D4).
2.3. ✅ Valider, choix de catégorie, Ignorer, SnackBar avec « Annuler »
     (D7, D8).

## 3. Coller un SMS

3.1. ✅ Écran : champ texte, bouton « Coller », choix de l'opérateur,
     import et message de résultat (D9).

## 4. Textes et tests d'écran

4.1. ✅ Textes FR/EN (ARB) et libellés d'accessibilité (D11).
4.2. ✅ Tests de widget : badge et compte ; carte (dépense, revenu,
     dépôt/retrait, frais) ; valider avec la catégorie suggérée ou
     changée ; ignorer ; annuler ; coller un SMS (ajouté, déjà connu, non
     reconnu) ; état vide ; anglais ; **360 dp** FR et EN avec contrepartie
     longue.

## 5. Finalisation

5.1. ✅ Cocher l'étape 4.5 dans `specs/roadmap.md` avec le lien vers ce
     dossier.
5.2. Copie propre, pousser la branche, ouvrir la pull request, dérouler
     [validation.md](validation.md) (dont la revue sur le Pixel), puis
     fusionner la PR dans `main`.
