# Étape 7.3 — Export CSV : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et
`flutter test` verts.

## 1. Écriture CSV (Dart pur)

1.1. `csvCell(String)` : guillemets et doublement, protection contre
     l'injection de formules (D4, D5).
1.2. `csvDocument(header, rows)` : séparateur `;`, fin de ligne `\r\n`,
     BOM UTF-8 au début des octets (D4).
1.3. `csvAmount(minorUnits, currency)` : unités principales, virgule
     décimale, sans séparateur de milliers, valeur absolue (D4).
1.4. Tests : séparateur, guillemets, accents, sauts de ligne, `=` `+` `-`
     `@` tabulation, espaces de bord, devises à 0, 2 et 3 décimales, grands
     montants, BOM.

## 2. Données et fichiers

2.1. Lecture en une transaction des lignes non supprimées : transactions
     avec catégorie, dettes avec personne et total remboursé, remboursements
     avec leur dette (D3).
2.2. Construction des trois tableaux selon la langue (en-têtes, types,
     sens, source, statut, nom des catégories par défaut) (D2).
2.3. Écriture des fichiers dans le dossier temporaire avec leurs noms datés,
     suppression si le partage est abandonné, nettoyage au prochain export et au
     lancement (D6).
2.4. Tests sur base en mémoire : colonnes et ordre, montants décimaux,
     lignes supprimées exclues, catégorie archivée, personne absente,
     statuts, langue FR et EN, base vide.

## 3. Interface

3.1. Dépendances `share_plus` et `path_provider`, configuration Android
     (fournisseur de fichiers) et iOS si nécessaire.
3.2. Interface `FileSharer` et son adaptateur `share_plus`, fausse
     implémentation pour les tests.
3.3. Tuile « Exporter en CSV » des Réglages : progression, partage, message
     « Rien à exporter », message d'erreur (D1, D6).
3.4. Textes FR/EN (ARB), `flutter gen-l10n`.
3.5. Tests de widgets : tuile, export réussi, base vide, erreur, fichiers
     supprimés après partage, textes en anglais.

## 4. Essai réel et finalisation

4.1. Documentation (`docs/`) : format, colonnes, limites ; `specs/roadmap.md` :
     7.3 cochée avec le lien vers ce dossier.
4.2. Essai à la main sur le Pixel (D8), dérouler `validation.md`, pousser la
     branche, ouvrir la pull request.
