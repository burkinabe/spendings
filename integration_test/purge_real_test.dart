// Essai réel de la purge des tombstones (étape 6.9, D7). MANUEL, hors CI.
//
// Lancer sur un appareil Android avec un compte Google de test :
//   flutter test integration_test/purge_real_test.dart -d <appareil>
//
// Deux gestes sont attendus sur l'appareil : choisir le compte, puis
// accepter l'accès au dossier caché de l'application. Le test simule deux
// appareils (deux bases en mémoire) sur `spendings-purge-test.json` (jamais
// sur la vraie sauvegarde) avec une horloge avancée de 100 jours, et supprime
// le fichier à la fin.
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/drive/drive_access.dart';
import 'package:spendings/data/drive/drive_client.dart';
import 'package:spendings/data/drive/google_drive_client.dart';
import 'package:spendings/data/snapshot/snapshot.dart';
import 'package:spendings/data/snapshot/snapshot_exporter.dart';
import 'package:spendings/data/snapshot/snapshot_restorer.dart';
import 'package:spendings/features/account/data/backup_state.dart';
import 'package:spendings/features/account/data/plugin_google_account_service.dart';
import 'package:spendings/features/account/data/sync_service.dart';

const _testFile = 'spendings-purge-test.json';

/// « Maintenant » de l'essai : 100 jours après les anciennes suppressions.
final _now = DateTime.utc(2027, 3, 15, 12);
final _old = DateTime.utc(2026, 12, 5, 10);
final _recent = DateTime.utc(2027, 3, 10, 10);

String _id(int n) => '00000000-0000-0000-0000-${n.toString().padLeft(12, '0')}';

/// Un appareil simulé : sa base et son service de synchro.
class _Device {
  _Device(this.name, DriveClient client, DriveAccessTokenSource access)
    : db = AppDatabase(NativeDatabase.memory()) {
    service = SyncService(
      client: client,
      access: access,
      exporter: SnapshotExporter(db, now: () => _now),
      restorer: SnapshotRestorer(db),
      store: BackupStateStore(db),
      accountId: 'essai-reel',
      fileName: _testFile,
      now: () => _now,
    );
  }

  final String name;
  final AppDatabase db;
  late final SyncService service;

  /// Ajoute une personne ; [deletedAt] en fait un tombstone.
  Future<void> addPerson(int n, String label, {DateTime? deletedAt}) => db
      .into(db.people)
      .insert(
        PeopleCompanion.insert(
          id: _id(n),
          name: label,
          updatedAt: deletedAt ?? _old,
          deletedAt: Value(deletedAt),
          deviceId: name,
        ),
      );

  Future<List<String>> people() async => [
    for (final p in (await SnapshotExporter(db).export()).people) p.name,
  ];
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tombstones de plus de 90 jours retirés de Drive et des bases', (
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

    Future<List<String>> remotePeople() async {
      final file = (await client.findByName(_testFile))!;
      return [
        for (final p in Snapshot.fromBytes(await client.read(file.id)).people)
          p.name,
      ];
    }

    final a = _Device('appareil-a', client, access);
    final b = _Device('appareil-b', client, access);
    addTearDown(a.db.close);
    addTearDown(b.db.close);

    // A : une personne active, une supprimée il y a 100 jours (périmée), une
    // supprimée il y a 5 jours (récente).
    await a.addPerson(1, 'Awa');
    await a.addPerson(2, 'Ancienne A', deletedAt: _old);
    await a.addPerson(3, 'Récente', deletedAt: _recent);
    expect(await a.service.sync(), SyncOutcome.synced);

    // Le fichier Drive et la base de A n'ont plus que l'active et la récente.
    expect(await remotePeople(), ['Awa', 'Récente']);
    expect(await a.people(), ['Awa', 'Récente']);

    // B : une active et une périmée qui n'existe pas dans le fichier.
    await b.addPerson(4, 'Moussa');
    await b.addPerson(5, 'Ancienne B', deletedAt: _old);
    expect(await b.service.sync(), SyncOutcome.synced);

    // Lignes triées par identifiant. Le tombstone périmé de B n'est ni dans le fichier ni dans sa base.
    expect(await remotePeople(), ['Awa', 'Récente', 'Moussa']);
    expect(await b.people(), ['Awa', 'Récente', 'Moussa']);

    // A converge, sans rien faire revenir.
    expect(await a.service.sync(), SyncOutcome.synced);
    expect(await a.people(), await b.people());

    // Nettoyage.
    final file = (await client.findByName(_testFile))!;
    await client.delete(file.id);
    expect(await client.findByName(_testFile), isNull);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
