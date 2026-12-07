// Essai réel de la restauration (étape 6.4, D8). MANUEL, hors CI.
//
// Lancer sur un appareil Android avec un compte Google de test :
//   flutter test integration_test/restore_real_test.dart -d <appareil>
//
// Deux gestes sont attendus sur l'appareil : choisir le compte, puis
// accepter l'accès au dossier caché de l'application. Le test travaille sur
// `spendings-restore-test.json` (jamais sur la vraie sauvegarde) avec deux
// bases en mémoire, et supprime le fichier à la fin.
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/drive/drive_access.dart';
import 'package:spendings/data/drive/google_drive_client.dart';
import 'package:spendings/data/snapshot/snapshot_exporter.dart';
import 'package:spendings/data/snapshot/snapshot_restorer.dart';
import 'package:spendings/features/account/data/backup_state.dart';
import 'package:spendings/features/account/data/plugin_google_account_service.dart';
import 'package:spendings/features/account/data/restore_service.dart';
import 'package:spendings/features/account/data/sync_service.dart';

const _testFile = 'spendings-restore-test.json';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sauvegarde, appareil vide, restauration', (tester) async {
    final account = PluginGoogleAccountService();
    final user = await account.signIn(); // geste 1 : choisir le compte
    final access = DriveAccess(() => account.driveAuthorization);
    expect(await access.requestAccess(), isTrue); // geste 2 : consentement
    final client = GoogleDriveClient(access: access);

    // Nettoyage d'un éventuel reste d'un essai précédent.
    final leftover = await client.findByName(_testFile);
    if (leftover != null) await client.delete(leftover.id);

    // Appareil A : une personne, sauvegardée sur Drive.
    final source = AppDatabase(NativeDatabase.memory());
    addTearDown(source.close);
    await source
        .into(source.people)
        .insert(
          PeopleCompanion.insert(
            id: '00000000-0000-0000-0000-0000000000aa',
            name: 'Awa',
            phone: const Value('+22670000000'),
            updatedAt: DateTime.utc(2026, 12, 4),
            deviceId: 'appareil-a',
          ),
        );
    final backup = SyncService(
      client: client,
      access: access,
      exporter: SnapshotExporter(source),
      restorer: SnapshotRestorer(source),
      store: BackupStateStore(source),
      accountId: user.id,
      fileName: _testFile,
    );
    expect(await backup.sync(), SyncOutcome.synced);

    // Appareil B : vide. L'invitation (vérification silencieuse) apparaît.
    final target = AppDatabase(NativeDatabase.memory());
    addTearDown(target.close);
    final restore = RestoreService(
      client: client,
      access: access,
      restorer: SnapshotRestorer(target),
      store: BackupStateStore(target),
      accountId: user.id,
      fileName: _testFile,
    );
    expect(await restore.restoreAvailable(), isTrue);

    // Restauration sans confirmation : les données de A arrivent sur B.
    expect(await restore.restore(), RestoreOutcome.restored);
    final restored = await SnapshotExporter(target).export();
    final original = await SnapshotExporter(source).export();
    expect(restored.people, original.people);
    expect(restored.categories, original.categories);
    expect(restored.people.single.name, 'Awa');

    // La synchro suivante de B passe sans confirmation.
    final syncOfTarget = SyncService(
      client: client,
      access: access,
      exporter: SnapshotExporter(target),
      restorer: SnapshotRestorer(target),
      store: BackupStateStore(target),
      accountId: user.id,
      fileName: _testFile,
    );
    expect(await syncOfTarget.sync(), SyncOutcome.synced);

    // B a maintenant des données : l'invitation disparaît, la restauration
    // demande confirmation.
    expect(await restore.restoreAvailable(), isFalse);
    expect(await restore.restore(), RestoreOutcome.confirmationRequired);
    expect(
      await restore.restore(confirmOverwrite: true),
      RestoreOutcome.restored,
    );

    // Nettoyage.
    final file = (await client.findByName(_testFile))!;
    await client.delete(file.id);
    expect(await client.findByName(_testFile), isNull);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
