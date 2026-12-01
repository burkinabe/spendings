# Étape 4.8 — Import ponctuel des anciens SMS : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze`, `flutter test`
et `./gradlew testDebugUnitTest` verts.

## 1. Lecture native (Kotlin)

1.1. ✅ Fonction pure de page : lignes `(id, address, body, date)` → SMS
     Mobile Money retenus (au plus `limit`) et curseur suivant (D4).
1.2. ✅ Méthode `readInbox` du canal : requête `content://sms/inbox` par
     curseur `(date, _id)`, hors du fil principal, erreurs sans contenu
     (D4, D7).
1.3. ✅ Tests JVM de la fonction de page : filtre, limite, curseur, page
     vide, fin de période.
1.4. ✅ `flutter build apk --debug` vert.

## 2. Import en Dart

2.1. ✅ `NativeSmsChannel.readInbox` et page renvoyée ; faux canal avec une
     « boîte de réception » en mémoire (D9).
2.2. ✅ `SmsHistoryImporter` : boucle de pages, `importSms`, comptes,
     progression, annulation, un seul import à la fois, refus hors
     `enabled` (D5, D7).
2.3. ✅ Calcul de la période (choix rapides, dates, 12 mois au plus, jours
     entiers en heure locale) (D2).
2.4. ✅ Tests : comptes (ajoutées, déjà connues dont opérations déjà
     validées, non reconnues) ; pagination sur plusieurs pages ;
     annulation ; erreur de lecture ; réimport → 0 ajoutée ; bornes de
     période.

## 3. Écrans

3.1. ✅ Écran d'import : choix, dates, progression, annulation, résultat,
     « Voir » (D2, D5, D6).
3.2. ✅ Accès : icône dans « À valider », tuile dans les Réglages, seulement
     si `enabled` (D1).
3.3. ✅ Proposition après l'activation (dialogue, import de 30 jours) (D3).
3.4. ✅ Textes FR/EN (ARB) et accessibilité (D10).
3.5. ✅ Tests de widget : accès selon l'état ; chaque choix ; dates
     personnalisées ; progression et annulation ; résultat et « Voir » ;
     erreur ; proposition après activation (Importer, Plus tard) ;
     anglais ; **360 dp** FR et EN.

## 4. Finalisation

4.1. ✅ Cocher l'étape 4.8 dans `specs/roadmap.md` avec le lien vers ce
     dossier.
4.2. Copie propre, pousser la branche, ouvrir la pull request, dérouler
     [validation.md](validation.md) (revue sur le Pixel), puis fusionner
     la PR dans `main`.
