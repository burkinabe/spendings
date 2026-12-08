# Étape 7.1 — Recherche : exigences

Branche : `feat/search` · Roadmap : étape 7.1 · Date : 2026-12-10

## Contexte

L'app s'utilise surtout par les listes (Transactions, Dettes, Personnes) et
leurs filtres (1.6, 2.x). Retrouver « le remboursement de Moussa » ou « le
marché de mars » demande de défiler. 7.1 ajoute une **recherche texte** :
notes, catégories, personnes et montants, sur un écran dédié. C'est le premier
pas de l'étape 7 « Confort d'usage ».

Règles reprises : tout se fait **hors-ligne et sur l'appareil**, aucune donnée
ne part ; textes uniquement via les ARB (FR, EN) ; jamais de `double` pour un
montant ni d'addition entre devises ; pas de migration ; le contenu saisi,
y compris la requête, n'est ni journalisé ni mémorisé.

## Périmètre

### Inclus

1. **Écran de recherche global** (D1) ouvert par une loupe dans la barre de
   chaque onglet principal.
2. **Résultats groupés** : Transactions, Dettes, Personnes ; un toucher ouvre
   l'écran existant (D2).
3. **Champs parcourus** : notes (transactions, dettes, remboursements), nom
   de catégorie, nom et téléphone des personnes, montants et devises (D3).
4. **Correspondance** insensible à la casse et aux accents, tous les mots
   requis (D4).
5. Textes FR/EN, états vides, accessibilité de la loupe.
6. **Essai réel** sur le Pixel (D8).

### Exclus

- Historique ou suggestions de recherches, requêtes mémorisées (D7).
- Mise en évidence des mots trouvés, tri par pertinence.
- Recherche dans les SMS Mobile Money non validés, les catégories comme
  résultat à part, les réglages.
- Filtres combinés à la recherche (période, type) ; table FTS, index ou
  migration.
- Recherche plein texte côté Drive.

## Décisions

- **D1. Entrée.** Un bouton loupe (`Icons.search`, infobulle « Rechercher »)
  dans l'`AppBar` de chacun des quatre onglets ouvre `/search`, route
  plein écran **hors** de la barre de navigation (comme l'écran des SMS) ;
  retour système ou flèche pour en sortir. L'écran affiche un champ de saisie
  focalisé, effaçable, dans la barre.
- **D2. Résultats.** Trois groupes, affichés seulement s'ils ont des
  résultats, chacun avec son titre et son nombre :
  - **Transactions** (date décroissante) : ligne comme dans la liste
    (catégorie, note, montant signé, date) ; toucher → modification de la
    transaction ;
  - **Dettes** (date décroissante) : ligne comme dans la liste des dettes
    (personne, sens, montant restant, statut) ; toucher → détail de la dette.
    Une dette est trouvée aussi par la note ou le montant d'un de ses
    remboursements ;
  - **Personnes** (ordre alphabétique) : nom, téléphone, solde ; toucher →
    détail de la personne.
  Pas plus de **50 lignes par groupe** affichées ; le titre donne le nombre
  total (« Transactions · 120 », la liste montre les 50 premières et une
  mention « Précisez votre recherche »). Les lignes supprimées (tombstones)
  ne sont jamais cherchées ; les catégories archivées le sont (leurs
  transactions existent encore).
- **D3. Texte consulté par élément.**
  - Transaction : note, nom affiché de sa catégorie (traduit pour une
    catégorie par défaut), montant, devise ;
  - Dette : note, nom de la personne, montant, devise, et notes et montants
    de ses remboursements actifs ;
  - Personne : nom, téléphone.
  Une personne trouvée par son nom fait aussi apparaître ses dettes (son nom
  fait partie du texte de la dette). Le **montant** est comparé en unités
  principales sans séparateur de milliers (« 5000 » trouve 5 000 F ;
  « 12,50 » ou « 12.50 » trouve 12,50 EUR) ; la devise se cherche par son
  code (« xof »).
- **D4. Correspondance.** La requête est coupée en **mots** (espaces) ; un
  élément correspond si **chaque mot** apparaît quelque part dans son texte
  (sous-chaîne). Comparaison sans casse et sans accents (« cafe » trouve
  « Café », « ouaga marche » trouve « Marché de Ouagadougou »), sur les
  lettres latines accentuées usuelles (français) ; les autres caractères sont
  comparés tels quels en minuscules. Requête vide ou d'espaces : aucun
  résultat, pas d'erreur. Fait en Dart sur les lignes actives chargées en une
  fois à l'ouverture de l'écran (quelques milliers au plus) : aucune
  migration, aucun index.
- **D5. Fraîcheur.** Les données sont chargées à l'ouverture de l'écran ; une
  saisie dans le champ relance seulement le filtrage (pas de requête SQL par
  frappe). Une modification faite depuis un résultat rafraîchit la recherche
  au retour.
- **D6. États.** Avant toute saisie : un texte d'aide (« Cherchez une note,
  une catégorie, une personne ou un montant »). Sans résultat :
  « Aucun résultat pour cette recherche ». Pendant le chargement initial :
  indicateur discret. Une erreur de lecture locale n'affiche aucun détail.
- **D7. Confidentialité.** La requête n'est ni écrite en base, ni mémorisée,
  ni journalisée, ni envoyée ; elle disparaît à la fermeture de l'écran. Rien
  de nouveau n'est synchronisé.
- **D8. Validation réelle.** Sur le Pixel, avec des données réelles ou de
  démonstration : trouver une transaction par un mot de sa note sans accent,
  par sa catégorie et par son montant ; trouver une dette par le nom de la
  personne et par la note d'un remboursement ; trouver une personne par son
  téléphone ; ouvrir chaque type de résultat ; vérifier le retour et la
  disparition d'une ligne supprimée.
