# Étape 1.8 — Devise par défaut : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Réglage stocké dans `app_meta`

1.1. `AppDatabase.watchMeta(key)` : flux d'une valeur locale.
1.2. `SettingsRepository` : `watchDefaultCurrency()` (XOF si absente ou
     inconnue, D3) et `setDefaultCurrency(currency)` (D1).
1.3. `defaultCurrencyProvider` (`StreamProvider<Currency>`).
1.4. Tests sur base en mémoire : valeur absente → XOF ; écrire puis relire ;
     code inconnu → XOF ; le flux émet après un changement.

## 2. Noms et feuille de choix des devises

2.1. ARB : `currencyName` (`select` sur les 12 codes, repli sur le code),
     textes du réglage et de la feuille (D9).
2.2. `currencySymbol(currency, locale)` à partir d'`intl`.
2.3. `showCurrencySheet(context, selected)` : feuille du bas, liste des
     devises (nom, code, symbole), devise courante cochée, texte « les
     transactions existantes gardent leur devise » en option (D4, D5).
2.4. Tests : chaque devise a un nom propre en FR et EN ; la feuille coche
     la devise courante et renvoie le choix.

## 3. Écran Réglages

3.1. Ligne « Devise par défaut » avec la devise courante ; la toucher ouvre
     la feuille ; le choix est enregistré (D5).
3.2. Tests de widget : affichage XOF au départ, choix EUR enregistré et
     affiché, texte sur les transactions existantes, anglais.

## 4. Formulaire de transaction

4.1. Remplacer la constante `defaultCurrency` par une devise d'état :
     réglage à l'ouverture (saisie, D6) ou devise de la transaction
     (modification, D7).
4.2. Suffixe du montant en bouton qui ouvre la feuille ; le choix ne
     touche pas au réglage (D6).
4.3. Lecture du montant et clavier selon la devise choisie (D8).
4.4. Garder `defaultCurrency` (XOF) seulement comme repli et pour les
     données de démo (D3, D10).
4.5. Tests de widget : saisie en EUR (`12,50` → 1250) avec le réglage EUR ;
     choix ponctuel USD sans changer le réglage ; `12,50` refusé en XOF ;
     modification d'une transaction XOF avec le réglage EUR : reste en XOF ;
     la liste et les totaux affichent chaque devise séparément.

## 5. Finalisation

5.1. Mettre à jour `docs/database.md` (clé `default_currency` dans
     `app_meta`) et `specs/tech-stack.md` (préférences dans `app_meta`).
5.2. Cocher l'étape 1.8 dans `specs/roadmap.md`.
5.3. Dérouler [validation.md](validation.md), puis fusionner dans `main`.
