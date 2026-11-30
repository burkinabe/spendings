# Étape 4.4 — Table `sms_imports` et dédoublonnage : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Table et migration

1.1. ✅ Table `sms_imports` (D2) avec l'index unique `dedup_key` et l'index
     `(status, occurred_at)` ; ajout à `AppDatabase`.
1.2. ✅ Migration v8 → v9 (D10) ; `dart run build_runner build` puis
     `dart run drift_dev make-migrations` (schéma v9 exporté).
1.3. ✅ Tests : **migration v8 → v9** depuis le schéma v8 réel avec des
     données (tout conservé, table et index créés) ; contraintes (montant
     > 0, frais ≥ 0, `dedup_key` unique).

## 2. Domaine

2.1. ✅ `SmsImportStatus` et modèle `SmsImport` (D1, D2).
2.2. ✅ Calcul de la clé de dédoublonnage (D3), fonction pure ; tests
     (référence, empreinte, normalisation de la contrepartie, minute).

## 3. Dépôt

3.1. ✅ `SmsImportRepository.importSms` et `SmsImportResult` (D4, D5).
3.2. ✅ `markAccepted`, `markIgnored` (D5, D6) ; `watchPending`,
     `watchPendingCount` (D7).
3.3. ✅ Provider Riverpod du dépôt.
3.4. ✅ Tests (base en mémoire) : import des fixtures réelles Orange et
     Moov ; doublon (même SMS deux fois, puis après décision) ;
     transaction SMS existante ou supprimée avec la même référence ;
     expéditeur inconnu, SMS non reconnu, texte trop long → rien stocké ;
     texte effacé à la décision ; transitions refusées hors `pending` ;
     ordre et compte des propositions en attente.

## 4. Finalisation

4.1. ✅ `docs/database.md` : table `sms_imports`, version 9, locale (D9).
4.2. ✅ Cocher l'étape 4.4 dans `specs/roadmap.md` avec le lien vers ce
     dossier.
4.3. Copie propre, pousser la branche, ouvrir la pull request, dérouler
     [validation.md](validation.md) (dont la mise à jour sur le Pixel),
     puis fusionner la PR dans `main`.
