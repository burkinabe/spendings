import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/drive/drive_access.dart';
import 'package:spendings/data/drive/drive_exception.dart';
import 'package:spendings/data/snapshot/snapshot.dart';
import 'package:spendings/data/snapshot/snapshot_exception.dart';
import 'package:spendings/data/snapshot/snapshot_exporter.dart';
import 'package:spendings/data/snapshot/snapshot_restorer.dart';
import 'package:spendings/features/account/data/backup_state.dart';
import 'package:spendings/features/account/data/restore_service.dart';
import 'package:spendings/features/account/data/sync_service.dart';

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

Matcher _driveFailure(DriveFailure failure) =>
    throwsA(isA<DriveException>().having((e) => e.failure, 'failure', failure));

Matcher _snapshotFailure(SnapshotFailure failure) => throwsA(
  isA<SnapshotException>().having((e) => e.failure, 'failure', failure),
);

void main() {
  late FakeDriveClient drive;
  late _Access access;
  late AppDatabase source;
  late AppDatabase target;

  setUp(() {
    drive = FakeDriveClient();
    access = _Access();
    source = memoryDatabase();
    target = memoryDatabase();
    addTearDown(source.close);
    addTearDown(target.close);
  });

  var counter = 0;
  Future<void> addPerson(AppDatabase db, String name) {
    counter++;
    return db
        .into(db.people)
        .insert(
          PeopleCompanion.insert(
            id: '00000000-0000-0000-0000-${counter.toString().padLeft(12, '0')}',
            name: name,
            updatedAt: _now,
            deviceId: 'd1',
          ),
        );
  }

  SyncService syncOf(AppDatabase db) => SyncService(
    client: drive,
    access: access,
    exporter: SnapshotExporter(db, now: () => _now),
    restorer: SnapshotRestorer(db),
    store: BackupStateStore(db),
    accountId: 'acc-1',
  );

  RestoreService restoreOf(AppDatabase db, {String account = 'acc-1'}) =>
      RestoreService(
        client: drive,
        access: access,
        restorer: SnapshotRestorer(db),
        store: BackupStateStore(db),
        accountId: account,
      );

  Future<Snapshot> exportOf(AppDatabase db) =>
      SnapshotExporter(db, now: () => _now).export();

  Future<void> seedRemoteFromSource() async {
    await addPerson(source, 'Awa');
    await addPerson(source, 'Moussa');
    expect(await syncOf(source).sync(), SyncOutcome.synced);
  }

  group('restore', () {
    test('aucun fichier : aucune sauvegarde', () async {
      expect(await restoreOf(target).restore(), RestoreOutcome.noBackup);
      expect(await SnapshotRestorer(target).hasUserData(), isFalse);
    });

    test('appareil vide : restaure sans confirmation', () async {
      await seedRemoteFromSource();

      final outcome = await restoreOf(target).restore();

      expect(outcome, RestoreOutcome.restored);
      final restored = await exportOf(target);
      expect(
        restored.people.map((p) => p.name),
        unorderedEquals(['Awa', 'Moussa']),
      );
      expect(restored.people, (await exportOf(source)).people);
    });

    test(
      'mémorise la révision : la sauvegarde suivante sans confirmation',
      () async {
        await seedRemoteFromSource();
        await restoreOf(target).restore();

        final state = await BackupStateStore(target).read();
        final remote = (await drive.findByName(snapshotFileName))!;
        expect(state!.accountId, 'acc-1');
        expect(state.revision, remote.revision);
        expect(state.savedAt, remote.modifiedTime);

        expect(await syncOf(target).sync(), SyncOutcome.synced);
      },
    );

    test(
      'données locales : confirmation, rien de changé tant que refusé',
      () async {
        await seedRemoteFromSource();
        await addPerson(target, 'Locale');
        final before = await exportOf(target);

        expect(
          await restoreOf(target).restore(),
          RestoreOutcome.confirmationRequired,
        );

        expect((await exportOf(target)).toBytes(), before.toBytes());
        expect(await BackupStateStore(target).read(), isNull);
      },
    );

    test(
      'confirmation acceptée : les données locales sont remplacées',
      () async {
        await seedRemoteFromSource();
        await addPerson(target, 'Locale');

        final outcome = await restoreOf(target).restore(confirmOverwrite: true);

        expect(outcome, RestoreOutcome.restored);
        final names = (await exportOf(target)).people.map((p) => p.name);
        expect(names, unorderedEquals(['Awa', 'Moussa']));
      },
    );

    test('fichier illisible : invalide, base inchangée', () async {
      await drive.create(
        snapshotFileName,
        Uint8List.fromList(utf8.encode('pas du json')),
      );
      await addPerson(target, 'Locale');
      final before = await exportOf(target);

      await expectLater(
        restoreOf(target).restore(confirmOverwrite: true),
        _snapshotFailure(SnapshotFailure.invalid),
      );

      expect((await exportOf(target)).toBytes(), before.toBytes());
    });

    test('version de format trop récente', () async {
      await seedRemoteFromSource();
      final info = (await drive.findByName(snapshotFileName))!;
      final document = jsonDecode(
        utf8.decode(await drive.read(info.id)),
      ) as Map<String, Object?>;
      drive.modifyExternally(
        info.id,
        Uint8List.fromList(
          utf8.encode(jsonEncode({...document, 'schemaVersion': 2})),
        ),
      );

      await expectLater(
        restoreOf(target).restore(),
        _snapshotFailure(SnapshotFailure.unsupportedVersion),
      );
      expect(await SnapshotRestorer(target).hasUserData(), isFalse);
    });

    test('snapshot incohérent : invalide, rien d\'écrit', () async {
      await seedRemoteFromSource();
      final info = (await drive.findByName(snapshotFileName))!;
      final document = jsonDecode(
        utf8.decode(await drive.read(info.id)),
      ) as Map<String, Object?>;
      final data = Map<String, Object?>.of(
        document['data']! as Map<String, Object?>,
      );
      data['debts'] = [
        {
          'id': '00000000-0000-0000-0000-000000009999',
          'updatedAt': '2026-12-04T09:00:00.000Z',
          'deletedAt': null,
          'deviceId': 'd1',
          'direction': 'i_owe',
          'personId': '00000000-0000-0000-0000-000000000777',
          'amountMinor': 100,
          'currency': 'XOF',
          'date': '2026-12-01',
          'dueDate': null,
          'note': null,
        },
      ];
      drive.modifyExternally(
        info.id,
        Uint8List.fromList(
          utf8.encode(jsonEncode({...document, 'data': data})),
        ),
      );

      await expectLater(
        restoreOf(target).restore(),
        _snapshotFailure(SnapshotFailure.invalid),
      );
      expect(await SnapshotRestorer(target).hasUserData(), isFalse);
      expect(await BackupStateStore(target).read(), isNull);
    });

    test('erreurs Drive : exception typée, base inchangée', () async {
      await seedRemoteFromSource();
      for (final failure in [
        DriveFailure.offline,
        DriveFailure.quota,
        DriveFailure.other,
      ]) {
        drive.failNext = failure;
        await expectLater(restoreOf(target).restore(), _driveFailure(failure));
        expect(await SnapshotRestorer(target).hasUserData(), isFalse);
      }
      expect(access.requestCalls, 0);
    });
  });

  group('consentement', () {
    test(
      'non autorisé puis accordé : un seul nouvel essai, restaurée',
      () async {
        await seedRemoteFromSource();
        drive.failNext = DriveFailure.notAuthorized;

        expect(await restoreOf(target).restore(), RestoreOutcome.restored);
        expect(access.requestCalls, 1);
      },
    );

    test('consentement refusé : accès refusé, rien lu ni écrit', () async {
      await seedRemoteFromSource();
      access.consentGranted = false;
      drive.failNext = DriveFailure.notAuthorized;

      expect(await restoreOf(target).restore(), RestoreOutcome.accessDenied);
      expect(access.requestCalls, 1);
      expect(await SnapshotRestorer(target).hasUserData(), isFalse);
    });

    test('toujours non autorisé : exception, sans boucle', () async {
      drive.failAlways = DriveFailure.notAuthorized;

      await expectLater(
        restoreOf(target).restore(),
        _driveFailure(DriveFailure.notAuthorized),
      );
      expect(access.requestCalls, 1);
    });
  });

  group('restoreAvailable (invitation silencieuse)', () {
    test('appareil vide et fichier présent : oui', () async {
      await seedRemoteFromSource();
      expect(await restoreOf(target).restoreAvailable(), isTrue);
    });

    test('aucun fichier : non', () async {
      expect(await restoreOf(target).restoreAvailable(), isFalse);
    });

    test('appareil avec données : non, sans appeler Drive', () async {
      await seedRemoteFromSource();
      await addPerson(target, 'Locale');
      final calls = drive.calls;

      expect(await restoreOf(target).restoreAvailable(), isFalse);
      expect(drive.calls, calls);
    });

    test('toute erreur : non, muet, aucune fenêtre', () async {
      await seedRemoteFromSource();
      for (final failure in [
        DriveFailure.notAuthorized,
        DriveFailure.offline,
        DriveFailure.quota,
        DriveFailure.other,
      ]) {
        drive.failNext = failure;
        expect(await restoreOf(target).restoreAvailable(), isFalse);
      }
      expect(access.requestCalls, 0);
    });
  });
}
