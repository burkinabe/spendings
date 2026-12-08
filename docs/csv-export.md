# Export CSV (étape 7.3)

Réglages → « Exporter en CSV » écrit les données dans des fichiers CSV et ouvre
la feuille de partage du système. Rien n'est envoyé par l'app : les fichiers ne
quittent l'appareil que vers la destination choisie par l'utilisateur.

## Fichiers

Trois fichiers au plus, nommés `spendings-<type>-AAAA-MM-JJ.csv` (la date est
celle du jour). Un fichier sans ligne n'est pas créé. Les noms de fichiers, les
en-têtes et les valeurs suivent la langue de l'app (FR ou EN).

| Fichier (FR) | Colonnes |
| --- | --- |
| `transactions` | Date, Type, Montant, Devise, Catégorie, Note, Source |
| `dettes` | Sens, Personne, Montant initial, Remboursé, Reste, Devise, Date, Échéance, Statut, Note |
| `remboursements` | Date, Personne, Sens, Montant, Devise, Note, Date de la dette |

Toutes les lignes non supprimées sont exportées (catégories archivées et dettes
soldées comprises), de la plus récente à la plus ancienne. Le statut d'une dette
est celui du jour de l'export. Un trop-perçu donne un reste de 0.

## Format « Excel français »

- séparateur `;`, fin de ligne `\r\n`, UTF-8 précédé du BOM ;
- cellule entre guillemets si elle contient `;`, `"`, un saut de ligne ou des
  espaces de bord (guillemets doublés) ;
- montants en unités principales, valeur absolue, sans séparateur de milliers,
  virgule décimale : `5000` (XOF), `12,50` (EUR). Le sens est dans la colonne
  Type ou Sens ;
- dates `AAAA-MM-JJ` ;
- aucun total : les montants restent par ligne et par devise.

## Sécurité des cellules

Une cellule de texte (note, personne, catégorie) qui commence par `=`, `+`, `-`,
`@`, une tabulation ou un retour chariot est précédée d'une apostrophe `'`, pour
qu'un tableur ne l'exécute jamais comme une formule. Les montants et les dates,
produits par l'app, ne sont pas modifiés.

## Fichiers temporaires

Les fichiers sont écrits dans le dossier temporaire privé de l'app
(`<cache>/export`).

- Feuille de partage fermée sans destination, ou erreur : fichiers supprimés
  aussitôt.
- Destination choisie : l'app de destination (Drive, messagerie…) peut lire le
  fichier après le retour de la feuille, donc les fichiers **restent** jusqu'au
  prochain export ou au prochain lancement de l'app, qui les suppriment.

Aucune permission de stockage n'est demandée.

## Limites

- Pas d'import CSV, pas de choix de période, de colonnes ou de séparateur.
- Le téléphone des personnes n'est pas exporté.
- Les tableurs en anglais attendent souvent la virgule comme séparateur et le
  point décimal : dans ce cas, choisir `;` à l'import (Excel : Données →
  Texte/CSV) ou utiliser Google Sheets (Fichier → Importer).
