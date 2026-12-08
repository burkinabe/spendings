# Étape 7.3 — Export CSV : exigences

Branche : `feat/csv-export` · Roadmap : étape 7.3 · Date : 2026-12-12

## Contexte

Les données vivent dans la base locale et, en copie, dans le Drive de
l'utilisateur sous une forme **illisible hors de l'app** (snapshot JSON,
6.2). Pour garder une trace, faire un bilan dans un tableur ou les remettre
à un comptable, l'utilisateur doit pouvoir **sortir ses données** dans un
format ouvert. 7.3 ajoute un **export CSV** des transactions et des dettes,
partagé par la feuille de partage du système.

Règles reprises : textes uniquement via les ARB (FR, EN) ; jamais de
`double` pour un montant ni d'addition entre devises ; pas de migration ni
de changement du snapshot ; rien du contenu exporté n'est journalisé.

## Périmètre

### Inclus

1. **Une action « Exporter en CSV »** dans les Réglages (D1).
2. **Trois fichiers** : transactions, dettes, remboursements (D2).
3. **Tout l'historique**, lignes supprimées exclues (D3).
4. **Format « Excel français »** : séparateur `;`, UTF-8 avec BOM, virgule
   décimale (D4).
5. **Protection contre l'injection de formules** dans les cellules de
   texte (D5).
6. **Partage par le système** (D6), sans permission ni compte.
7. Textes FR/EN : en-têtes, valeurs et messages suivent la langue de l'app.
8. **Essai réel** sur le Pixel (D8).

### Exclus

- Import CSV, export PDF ou Excel natif, export planifié ou automatique,
  envoi direct vers Drive ou un serveur.
- Choix de période, de colonnes ou de séparateur ; export des filtres
  affichés à l'écran.
- Export des catégories, des personnes seules ou des SMS Mobile Money non
  validés ; téléphone des personnes.
- Totaux ou sommes dans le fichier (les montants restent par ligne et par
  devise).

## Décisions

- **D1. Entrée.** Tuile « Exporter en CSV » dans les Réglages, sous la
  tuile des rappels. Un toucher génère les fichiers puis ouvre la feuille de
  partage. Pendant la génération, un indicateur de progression ; aucune
  confirmation préalable (l'utilisateur choisit ensuite la destination, ou
  annule). Base vide : message « Rien à exporter » et aucun partage.
- **D2. Fichiers et colonnes.** Trois fichiers partagés ensemble, nommés
  `spendings-transactions-AAAA-MM-JJ.csv`, `spendings-dettes-…csv` et
  `spendings-remboursements-…csv` (noms anglais `…-debts-…`,
  `…-repayments-…` si l'app est en anglais), la date étant celle du jour.
  Un fichier sans ligne n'est pas partagé.
  - **Transactions** (date décroissante) : Date, Type (Dépense / Revenu),
    Montant, Devise, Catégorie, Note, Source (Manuelle / SMS).
  - **Dettes** (date décroissante) : Sens (Je dois / On me doit),
    Personne, Montant initial, Remboursé, Reste, Devise, Date, Échéance,
    Statut, Note. Le statut est celui du jour de l'export (en cours,
    partiellement remboursée, en retard, soldée).
  - **Remboursements** (date décroissante) : Date, Personne, Sens,
    Montant, Devise, Note, Date de la dette.
- **D3. Périmètre des données.** Toutes les lignes non supprimées, y compris
  les catégories archivées et les dettes soldées. Le nom d'une catégorie par
  défaut est traduit dans la langue de l'app ; une personne supprimée ou
  absente donne une cellule vide.
- **D4. Format.** Séparateur `;`, fin de ligne `\r\n`, UTF-8 précédé du BOM
  (accents corrects dans Excel), cellules entre guillemets si elles
  contiennent `;`, `"`, un saut de ligne ou des espaces de bord (guillemets
  doublés). Montants en **unités principales**, sans séparateur de
  milliers, avec **virgule décimale** selon les décimales de la devise
  (5000 pour XOF, 12,50 pour EUR), toujours positifs : le sens est dans la
  colonne Type ou Sens. Dates `AAAA-MM-JJ`. Calcul sur des entiers en
  unités mineures, jamais de `double`.
- **D5. Injection de formules.** Une cellule de **texte** (note, nom,
  catégorie) commençant par `=`, `+`, `-`, `@`, tabulation ou retour
  chariot est précédée d'une apostrophe `'` pour qu'un tableur ne
  l'exécute jamais. Les montants et les dates, produits par l'app, ne sont
  pas concernés.
- **D6. Partage.** Les fichiers sont écrits dans le dossier temporaire privé
  de l'app, partagés avec `share_plus` (type `text/csv`). Si la feuille de
  partage est fermée **sans destination**, ou en cas d'erreur, ils sont
  supprimés aussitôt. Si une destination est choisie, l'app qui la gère peut
  lire le fichier après le retour de la feuille (Drive, messagerie) : les
  fichiers **restent** alors dans le dossier privé jusqu'au prochain export
  ou au prochain lancement, qui les suppriment. Aucune permission de
  stockage. Une erreur d'écriture ou de partage affiche un message générique,
  sans détail.
- **D7. Confidentialité.** L'export est une action volontaire : les données
  ne quittent l'appareil que vers la destination choisie par l'utilisateur
  dans la feuille de partage. Aucun contenu, nom ni montant n'est journalisé ;
  pas de nouvelle table ni de migration ; le fichier n'est jamais envoyé à
  Drive par l'app.
- **D8. Validation réelle.** Sur le Pixel, avec des données réelles ou de
  démonstration (notes accentuées, une note commençant par `=`, une dette
  partiellement remboursée) : exporter, enregistrer les fichiers (Drive ou
  Fichiers), les ouvrir dans un tableur, vérifier accents, colonnes,
  montants (virgule décimale), statuts, absence de formule exécutée et
  absence de fichier résiduel après le prochain export.
