# Étape 7.1 — Recherche : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et
`flutter test` verts.

## 1. Moteur de correspondance

1.1. Normalisation : minuscules, sans accents (table des lettres latines
     usuelles), mots séparés par les espaces (D4).
1.2. Texte consulté et montants : comparaison des montants en unités
     principales sans séparateur, virgule ou point décimal (D3).
1.3. `matchesQuery(query, haystack)` pur : tous les mots requis ; requête vide
     = rien.
1.4. Tests : casse, accents (é è ê ë à â ç î ï ô ù û œ), plusieurs mots dans
     le désordre, mot absent, requête vide ou d'espaces, montants (entier,
     décimal avec virgule et point, « 5000 » vs 5 000), code de devise, texte
     contenant des caractères non latins.

## 2. Données de recherche

2.1. Éléments de recherche en lecture seule : transactions, dettes (avec
     remboursements actifs), personnes, chargés en une fois depuis les
     lignes actives, avec le nom affiché des catégories (traduit si par
     défaut) (D2, D3, D5).
2.2. Fonction de recherche : filtre, tri, regroupement et plafond de 50 par
     groupe avec le total (D2).
2.3. Provider du texte saisi et des résultats ; aucune persistance (D7).
2.4. Tests sur base en mémoire : lignes supprimées ignorées, catégorie
     archivée trouvée, catégorie par défaut traduite (FR et EN), dette
     trouvée par personne ou remboursement, plafond et total, tri.

## 3. Interface

3.1. Route `/search` hors barre de navigation ; écran avec champ focalisé,
     effaçable, groupes, états vides et chargement (D1, D2, D6).
3.2. Loupe dans l'`AppBar` des quatre onglets ; navigation vers modification
     de transaction, détail de dette et de personne ; rafraîchissement au
     retour (D5).
3.3. Textes FR/EN (ARB), `flutter gen-l10n`.
3.4. Tests de widgets : entrée par chaque onglet, saisie, groupes,
     ouverture de chaque type de résultat, plafond et mention, états vides,
     textes en anglais, requête non mémorisée à la réouverture.

## 4. Essai réel et finalisation

4.1. Compléter la documentation (`README` ou docs) si une section décrit les
     écrans ; `specs/roadmap.md` : 7.1 cochée avec le lien vers ce dossier.
4.2. Essai à la main sur le Pixel (D8), dérouler `validation.md`, pousser la
     branche, ouvrir la pull request.
