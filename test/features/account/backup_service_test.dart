import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/drive/drive_access.dart';
import 'package:spendings/data/drive/drive_client.dart';
import 'package:spendings/data/drive/drive_exception.dart';
import 'package:spendings/data/drive/drive_file_info.dart';
import 'package:spendings/data/snapshot/snapshot.dart';
import 'package:spendings/data/snapshot/snapshot_exporter.dart';
import 'package:spendings/features/account/data/backup_service.dart';
import 'package:spendings/features/account/data/backup_state.dart';

import '../../data/drive/fake_drive_client.dart';
import '../../helpers.dart';

final _now = DateTime.utc(2026, 12, 4, 9);

class _Access implements DriveAccessTokenSource {
  bool consentGranted = true;
  int requestCalls = 0;

  @override
  Future<String> accessToken() async => 'tok';

  @override
  Future<String> refreshToken(String rejectedToken) async => 'tok';

  @override
  Future<bool> requestAccess() async {
    requestCalls++;
    return consentGranted;
  }
}

Matcher _failure(DriveFailure failure) =>
    throwsA(isA<DriveException>().having((e) => e.failure, 'failure', failure));

void main() {
  late AppDatabase db;
  late FakeDriveClient drive;
  late BackupStateStore store;
  late _Access access;

  setUp(() {
    db = memoryDatabase();
    addTearDown(db.close);
    drive = FakeDriveClient();
    store = BackupStateStore(db);
    access = _Access();
  });

  BackupService service({String account = 'acc-1'}) => BackupService(
    client: drive,
    access: access,
    exporter: SnapshotExporter(db, now: () => _now),
    store: store,
    accountId: account,
  );

  var personCount = 0;
  Future<void> addPerson(String name) {
    personCount++;
    return db
        .into(db.people)
        .insert(
          PeopleCompanion.insert(
            id: '00000000-0000-0000-0000-${personCount.toString().padLeft(12, '0')}',
            name: name,
            updatedAt: _now,
            deviceId: 'd1',
          ),
        );
  }

  Future<Uint8List> remoteBytes() async {
    final info = await drive.findByName(snapshotFileName);
    return drive.bytesOf(info!.id)!;
  }

  test('première sauvegarde : crée le fichier avec le snapshot', () async {
    await addPerson('Awa');

    final outcome = await service().backup();

    expect(outcome, BackupOutcome.saved);
    expect(drive.fileCount, 1);
    final snapshot = Snapshot.fromBytes(await remoteBytes());
    expect(snapshot.people.single.name, 'Awa');
    final state = await store.read();
    expect(state!.accountId, 'acc-1');
    expect(
      state.revision,
      (await drive.findByName(snapshotFileName))!.revision,
    );
    expect(state.savedAt, _now);
  });

  test('sauvegarde suivante : met à jour le même fichier', () async {
    await service().backup();
    await addPerson('Moussa');

    final outcome = await service().backup();

    expect(outcome, BackupOutcome.saved);
    expect(drive.fileCount, 1);
    expect(Snapshot.fromBytes(await remoteBytes()).people, hasLength(1));
    expect(
      (await store.read())!.revision,
      (await drive.findByName(snapshotFileName))!.revision,
    );
  });

  test('fichier d\'une autre version : confirmation, rien d\'écrit', () async {
    await service().backup();
    final before = (await store.read())!.revision;
    final info = (await drive.findByName(snapshotFileName))!;
    drive.modifyExternally(info.id, Uint8List.fromList(utf8.encode('{}')));

    final outcome = await service().backup();

    expect(outcome, BackupOutcome.confirmationRequired);
    expect(utf8.decode(await remoteBytes()), '{}');
    expect((await store.read())!.revision, before);
  });

  test('confirmation acceptée : le fichier est remplacé', () async {
    await service().backup();
    final before = (await store.read())!.revision;
    final info = (await drive.findByName(snapshotFileName))!;
    drive.modifyExternally(info.id, Uint8List.fromList(utf8.encode('{}')));

    final outcome = await service().backup(confirmOverwrite: true);

    expect(outcome, BackupOutcome.saved);
    expect(Snapshot.fromBytes(await remoteBytes()).deviceId, isNotEmpty);
    final after = (await store.read())!.revision;
    expect(after, isNot(before));
    expect(after, (await drive.findByName(snapshotFileName))!.revision);
  });

  test('jamais sauvegardé depuis cet appareil, fichier existant', () async {
    await drive.create(snapshotFileName, Uint8List.fromList([1]));

    expect(await service().backup(), BackupOutcome.confirmationRequired);
    expect(await remoteBytes(), [1]);
    expect(await store.read(), isNull);

    expect(await service().backup(confirmOverwrite: true), BackupOutcome.saved);
  });

  test('autre compte connecté : traité comme jamais sauvegardé', () async {
    await service().backup();

    final other = service(account: 'acc-2');
    expect(await other.lastBackup(), isNull);
    expect(await other.backup(), BackupOutcome.confirmationRequired);
    expect(await other.backup(confirmOverwrite: true), BackupOutcome.saved);
    expect((await other.lastBackup())!.accountId, 'acc-2');
    expect(await service().lastBackup(), isNull);
  });

  test('modifié pendant l\'envoi : retour à la confirmation', () async {
    await service().backup();
    final racingService = BackupService(
      client: _UpdateFailsClient(drive, DriveFailure.modifiedElsewhere),
      access: access,
      exporter: SnapshotExporter(db, now: () => _now),
      store: store,
      accountId: 'acc-1',
    );

    final before = (await store.read())!.revision;
    expect(await racingService.backup(), BackupOutcome.confirmationRequired);
    expect((await store.read())!.revision, before);
  });

  test('fichier supprimé côté Drive : recréé sans confirmation', () async {
    await service().backup();
    final info = (await drive.findByName(snapshotFileName))!;
    await drive.delete(info.id);

    expect(await service().backup(), BackupOutcome.saved);
    expect(drive.fileCount, 1);
  });

  test('échec Drive : exception typée, rien de mémorisé', () async {
    for (final failure in [
      DriveFailure.offline,
      DriveFailure.quota,
      DriveFailure.other,
    ]) {
      drive.failNext = failure;
      await expectLater(service().backup(), _failure(failure));
      expect(await store.read(), isNull);
      expect(drive.fileCount, 0);
    }
  });

  test('échec à l\'écriture après lecture : état précédent conservé', () async {
    await service().backup();
    final before = await store.read();
    final failingService = BackupService(
      client: _UpdateFailsClient(drive, DriveFailure.offline),
      access: access,
      exporter: SnapshotExporter(db, now: () => _now),
      store: store,
      accountId: 'acc-1',
    );

    await expectLater(failingService.backup(), _failure(DriveFailure.offline));
    expect(await store.read(), before);
  });

  group('consentement', () {
    test(
      'accès non accordé puis accordé : un seul nouvel essai, succès',
      () async {
        drive.failNext = DriveFailure.notAuthorized;

        expect(await service().backup(), BackupOutcome.saved);
        expect(access.requestCalls, 1);
        expect(drive.fileCount, 1);
      },
    );

    test('consentement refusé : accès refusé, rien envoyé', () async {
      access.consentGranted = false;
      drive.failNext = DriveFailure.notAuthorized;

      expect(await service().backup(), BackupOutcome.accessDenied);
      expect(access.requestCalls, 1);
      expect(drive.fileCount, 0);
      expect(await store.read(), isNull);
    });

    test(
      'toujours non autorisé après consentement : exception, sans boucle',
      () async {
        drive.failAlways = DriveFailure.notAuthorized;

        await expectLater(
          service().backup(),
          _failure(DriveFailure.notAuthorized),
        );
        expect(access.requestCalls, 1);
      },
    );

    test('aucune fenêtre quand tout va bien ou sur une autre erreur', () async {
      await service().backup();
      drive.failNext = DriveFailure.offline;
      await expectLater(service().backup(), _failure(DriveFailure.offline));

      expect(access.requestCalls, 0);
    });
  });

  group('BackupStateStore', () {
    test('aller-retour et valeurs incomplètes', () async {
      expect(await store.read(), isNull);
      final state = BackupState(
        accountId: 'a',
        revision: 'rev-4',
        savedAt: DateTime.utc(2026, 12, 4, 9),
      );
      await store.write(state);
      expect(await store.read(), state);

      await db.writeMeta(BackupStateStore.revisionKey, '');
      expect(await store.read(), isNull);
    });

    test('rien dans le snapshot', () async {
      await service().backup();
      final text = utf8.decode(await remoteBytes());
      expect(text, isNot(contains('backup_')));
      expect(text, isNot(contains('acc-1')));
    });
  });
}

/// Client dont toutes les mises à jour échouent avec [error] ; le reste est
/// délégué au faux.
class _UpdateFailsClient implements DriveClient {
  _UpdateFailsClient(this._inner, this.error);

  final FakeDriveClient _inner;
  final DriveFailure error;

  @override
  Future<DriveFileInfo?> findByName(String name) => _inner.findByName(name);

  @override
  Future<Uint8List> read(String fileId) => _inner.read(fileId);

  @override
  Future<DriveFileInfo> create(
    String name,
    Uint8List bytes, {
    String mimeType = 'application/json',
  }) => _inner.create(name, bytes, mimeType: mimeType);

  @override
  Future<DriveFileInfo> update(
    String fileId,
    Uint8List bytes, {
    String? expectedRevision,
  }) async => throw DriveException(error);

  @override
  Future<void> delete(String fileId) => _inner.delete(fileId);
}
