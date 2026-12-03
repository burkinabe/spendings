# Étape 6.2 — Export snapshot : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et
`flutter test` verts.

## 1. Modèle et erreurs

1.1. ✅ `SnapshotFailure` (`invalid`, `unsupportedVersion`) et
     `SnapshotException` (D5).
1.2. ✅ Modèle `Snapshot` : enveloppe et listes de lignes des cinq tables,
     `snapshotFormatVersion = 1` (D1, D2).
1.3. ✅ Conversion ligne ↔ JSON pour chaque table, dates UTC et jours
     civils (D3).

## 2. Sérialisation

2.1. ✅ `Snapshot.toBytes()` : ordre des clés fixe, lignes triées par `id`
     (D3).
2.2. ✅ `Snapshot.fromBytes()` : validation stricte et erreurs typées (D5).
2.3. ✅ Tests : aller-retour, déterminisme, champs manquants, mauvais types,
     version trop récente, octets invalides, champs inconnus ignorés.

## 3. Export depuis la base

3.1. ✅ `SnapshotExporter` : lecture des cinq tables dans une transaction,
     avec tombstones, sans `sms_imports` ni `app_meta` (D1, D4).
3.2. ✅ `deviceId` de l'appareil et `exportedAt` injectable pour les tests.
3.3. ✅ Tests sur base en mémoire : contenu complet, suppressions incluses,
     exclusions, cohérence, base vide.
3.4. ✅ Provider `snapshotExporterProvider` (sans écran) ; garde-fou : le
     snapshot n'est jamais écrit dans les journaux (D6).

## 4. Finalisation

4.1. ✅ Cocher 6.2 dans `specs/roadmap.md` avec le lien vers ce dossier.
4.2. Dérouler `validation.md`, pousser la branche, ouvrir la pull request.
