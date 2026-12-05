// Essai réel de la synchro (étape 6.6, D6). MANUEL, hors CI.
//
// Lancer sur un appareil Android avec un compte Google de test :
//   flutter test integration_test/sync_real_test.dart -d <appareil>
//
// Deux gestes sont attendus sur l'appareil : choisir le compte, puis
// accepter l'accès au dossier caché de l'application. Le test simule deux
// appareils (deux bases en mémoire, deux identifiants d'appareil) sur
// `spendings-sync-test.json` (jamais sur la vraie sauvegarde) et supprime le
// fichier à la fin.
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/drive/drive_access.dart';
import 'package:spendings/data/drive/drive_client.dart';
import 'package:spendings/data/drive/google_drive_client.dart';
import 'package:spendings/data/snapshot/snapshot_exporter.dart';
import 'package:spendings/data/snapshot/snapshot_restorer.dart';
import 'package:spendings/features/account/data/backup_state.dart';
import 'package:spendings/features/account/data/plugin_google_account_service.dart';
import 'package:spendings/features/account/data/sync_service.dart';

const _testFile = 'spendings-sync-test.json';

DateTime _at(int minute) => DateTime.utc(2026, 12, 5, 10, minute);

String _id(int n) => '00000000-0000-0000-0000-${n.toString().padLeft(12, '0')}';

/// Un appareil simulé : sa base, son état mémorisé, son service de synchro.
class _Device {
  _Device(this.name, DriveClient client, DriveAccessTokenSource access)
    : db = AppDatabase(NativeDatabase.memory()) {
    service = SyncService(
      client: client,
      access: access,
      exporter: SnapshotExporter(db),
      restorer: SnapshotRestorer(db),
      store: BackupStateStore(db),
      accountId: 'essai-reel',
      fileName: _testFile,
    );
  }

  final String name;
  final AppDatabase db;
  late final SyncService service;

  Future<void> addPerson(int n, String label, {int at = 0}) => db
      .into(db.people)
      .insert(
        PeopleCompanion.insert(
          id: _id(n),
          name: label,
          updatedAt: _at(at),
          deviceId: name,
        ),
      );

  Future<void> editPerson(
    int n, {
    required int at,
    String? label,
    bool delete = false,
  }) => (db.update(db.people)..where((t) => t.id.equals(_id(n)))).write(
    PeopleCompanion(
      name: label == null ? const Value.absent() : Value(label),
      updatedAt: Value(_at(at)),
      deletedAt: delete ? Value(_at(at)) : const Value.absent(),
      deviceId: Value(name),
    ),
  );

  Future<List<PersonRow>> people() async =>
      (await SnapshotExporter(db).export()).people;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('deux appareils : création, fusion, conflit, suppression', (
    tester,
  ) async {
    final account = PluginGoogleAccountService();
    await account.signIn(); // geste 1 : choisir le compte
    final access = DriveAccess(() => account.driveAuthorization);
    expect(await access.requestAccess(), isTrue); // geste 2 : consentement
    final client = GoogleDriveClient(access: access);

    // Nettoyage d'un éventuel reste d'un essai précédent.
    final leftover = await client.findByName(_testFile);
    if (leftover != null) await client.delete(leftover.id);

    final a = _Device('appareil-a', client, access);
    final b = _Device('appareil-b', client, access);
    addTearDown(a.db.close);
    addTearDown(b.db.close);

    // A crée le fichier avec « Awa ».
    await a.addPerson(1, 'Awa');
    expect(await a.service.sync(), SyncOutcome.synced);
    expect(await client.findByName(_testFile), isNotNull);

    // B ajoute « Moussa » et se synchronise : fusion sans confirmation.
    await b.addPerson(2, 'Moussa');
    expect(await b.service.sync(), SyncOutcome.synced);
    expect((await b.people()).map((p) => p.name), ['Awa', 'Moussa']);

    // A récupère « Moussa ».
    expect(await a.service.sync(), SyncOutcome.synced);
    expect(await a.people(), await b.people());

    // Modification concurrente : la plus récente (B) gagne partout.
    await a.editPerson(1, at: 3, label: 'Awa (A)');
    await b.editPerson(1, at: 7, label: 'Awa (B)');
    expect(await a.service.sync(), SyncOutcome.synced);
    expect(await b.service.sync(), SyncOutcome.synced);
    expect(await a.service.sync(), SyncOutcome.synced);
    expect((await a.people()).first.name, 'Awa (B)');
    expect(await a.people(), await b.people());

    // Suppression : le tombstone de A arrive sur B.
    await a.editPerson(2, at: 9, delete: true);
    expect(await a.service.sync(), SyncOutcome.synced);
    expect(await b.service.sync(), SyncOutcome.synced);
    expect((await b.people()).last.deletedAt, _at(9));

    // Une synchro sans changement reste stable.
    final before = await a.people();
    expect(await a.service.sync(), SyncOutcome.synced);
    expect(await a.people(), before);

    // Nettoyage.
    final file = (await client.findByName(_testFile))!;
    await client.delete(file.id);
    expect(await client.findByName(_testFile), isNull);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
