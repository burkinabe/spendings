# Base de données locale (Drift)

La base SQLite locale est la source de vérité de l'interface. Code : `lib/data/database/`.

## Règles

- Chaque table synchronisée avec Google Drive utilise le mixin `SyncColumns`
  (`id` UUID, `updatedAt`, `deletedAt`, `deviceId`). On ne supprime jamais une
  ligne synchronisée : on remplit `deletedAt`.
- Les montants sont des entiers en unités mineures + un code devise (voir `Money`).
- Les dates sont stockées en texte ISO-8601 (`build.yaml`), en UTC.
- `app_meta` contient les valeurs propres à l'appareil, jamais synchronisées.

## Générer le code

```powershell
dart run build_runner build
```

## Changer le schéma

1. Modifier ou ajouter les tables (et les déclarer dans `@DriftDatabase`).
2. Incrémenter `schemaVersion` dans `app_database.dart`.
3. Régénérer le code, puis exporter le schéma et les aides de migration :

   ```powershell
   dart run build_runner build
   ```

   ```powershell
   dart run drift_dev make-migrations
   ```

   Cela ajoute `drift_schemas/app_database/drift_schema_vN.json`, crée
   `lib/data/database/app_database.steps.dart` et des tests de migration dans
   `test/drift/app_database/`.
4. Écrire l'étape dans `migration` :

   ```dart
   onUpgrade: stepByStep(
     from1To2: (m, schema) async {
       await m.createTable(schema.transactions);
     },
   ),
   ```

5. Compléter les tests générés (données avant/après) et lancer `flutter test`.

Les fichiers `drift_schemas/*.json` sont versionnés : ils décrivent chaque
schéma publié et ne doivent jamais être modifiés à la main.
