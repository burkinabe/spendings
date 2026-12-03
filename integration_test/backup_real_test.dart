// Essai réel de la sauvegarde manuelle (étape 6.3, D7). MANUEL, hors CI.
//
// Lancer sur un appareil Android avec un compte Google de test :
//   flutter test integration_test/backup_real_test.dart -d <appareil>
//
// Deux gestes sont attendus sur l'appareil : choisir le compte, puis
// accepter l'accès au dossier caché de l'application. Le test travaille sur
// `spendings-backup-test.json` (jamais sur la vraie sauvegarde) avec une
// base vide en mémoire, et supprime le fichier à la fin.
import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/drive/drive_access.dart';
import 'package:spendings/data/drive/google_drive_client.dart';
import 'package:spendings/data/snapshot/snapshot.dart';
import 'package:spendings/data/snapshot/snapshot_exporter.dart';
import 'package:spendings/features/account/data/backup_service.dart';
import 'package:spendings/features/account/data/backup_state.dart';
import 'package:spendings/features/account/data/plugin_google_account_service.dart';

const _testFile = 'spendings-backup-test.json';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sauvegarde, mise à jour et écrasement protégé', (tester) async {
    final account = PluginGoogleAccountService();
    final user = await account.signIn(); // geste 1 : choisir le compte
    final access = DriveAccess(() => account.driveAuthorization);
    expect(await access.requestAccess(), isTrue); // geste 2 : consentement

    final client = GoogleDriveClient(access: access);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final service = BackupService(
      client: client,
      access: access,
      exporter: SnapshotExporter(db),
      store: BackupStateStore(db),
      accountId: user.id,
      fileName: _testFile,
    );

    // Nettoyage d'un éventuel reste d'un essai précédent.
    final leftover = await client.findByName(_testFile);
    if (leftover != null) await client.delete(leftover.id);

    // 1. Première sauvegarde : création.
    expect(await service.backup(), BackupOutcome.saved);
    final first = (await client.findByName(_testFile))!;
    expect(
      Snapshot.fromBytes(await client.read(first.id)).deviceId,
      isNotEmpty,
    );
    expect((await service.lastBackup())!.revision, first.revision);

    // 2. Seconde sauvegarde : mise à jour, nouvelle révision (et pas de
    //    confirmation : la révision lue après coup est stable).
    expect(await service.backup(), BackupOutcome.saved);
    final second = (await client.findByName(_testFile))!;
    expect(second.id, first.id);
    expect(second.revision, isNot(first.revision));

    // 3. Un autre appareil modifie le fichier : confirmation, rien d'écrit.
    final other = Uint8List.fromList(utf8.encode('{"autre":"appareil"}'));
    final changed = await client.update(second.id, other);
    expect(changed.revision, isNot(second.revision));
    expect(await service.backup(), BackupOutcome.confirmationRequired);
    expect(utf8.decode(await client.read(second.id)), '{"autre":"appareil"}');

    // 4. Confirmation : le fichier est remplacé par le snapshot.
    expect(await service.backup(confirmOverwrite: true), BackupOutcome.saved);
    expect(Snapshot.fromBytes(await client.read(second.id)).people, isEmpty);

    // Nettoyage.
    await client.delete(second.id);
    expect(await client.findByName(_testFile), isNull);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
