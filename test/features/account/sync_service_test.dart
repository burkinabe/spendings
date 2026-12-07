import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/drive/drive_access.dart';
import 'package:spendings/data/drive/drive_client.dart';
import 'package:spendings/data/drive/drive_exception.dart';
import 'package:spendings/data/drive/drive_file_info.dart';
import 'package:spendings/data/snapshot/snapshot.dart';
import 'package:spendings/data/snapshot/snapshot_exception.dart';
import 'package:spendings/data/snapshot/snapshot_exporter.dart';
import 'package:spendings/data/snapshot/snapshot_fingerprint.dart';
import 'package:spendings/data/snapshot/snapshot_restorer.dart';
import 'package:spendings/features/account/data/backup_state.dart';
import 'package:spendings/features/account/data/sync_service.dart';

import '../../data/drive/fake_drive_client.dart';
import '../../helpers.dart';

DateTime _at(int minute) => DateTime.utc(2026, 12, 5, 10, minute);
final _now = DateTime.utc(2026, 12, 5, 12);

/// Horloge du service (étape 6.9) ; remise à [_now] avant chaque test.
DateTime _clock = _now;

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

/// Simule des écritures concurrentes : avant les [races] premiers envois, un
/// autre appareil modifie le fichier ; [beforeUpdate] s'exécute avant chaque
/// envoi (saisie locale pendant la synchro).
class _RacyClient implements DriveClient {
  _RacyClient(this._inner, {this.races = 0});

  final FakeDriveClient _inner;
  int races;
  int updates = 0;
  Future<void> Function()? beforeUpdate;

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
  }) async {
    updates++;
    await beforeUpdate?.call();
    if (races > 0) {
      races--;
      _inner.modifyExternally(fileId, _inner.bytesOf(fileId)!);
    }
    return _inner.update(fileId, bytes, expectedRevision: expectedRevision);
  }

  @override
  Future<void> delete(String fileId) => _inner.delete(fileId);
}

Matcher _failure(DriveFailure failure) =>
    throwsA(isA<DriveException>().having((e) => e.failure, 'failure', failure));

/// Un appareil : sa base, son état mémorisé et son accès Drive.
class _Device {
  _Device(this.name, DriveClient client, {_Access? access})
    : db = memoryDatabase(),
      access = access ?? _Access() {
    store = BackupStateStore(db);
    exporter = SnapshotExporter(db, now: () => _now);
    service = SyncService(
      client: client,
      access: this.access,
      exporter: exporter,
      restorer: SnapshotRestorer(db),
      store: store,
      accountId: 'acc-1',
      now: () => _clock,
    );
  }

  final String name;
  final AppDatabase db;
  final _Access access;
  late final BackupStateStore store;
  late final SnapshotExporter exporter;
  late final SyncService service;

  Future<void> addPerson(int n, {int at = 0, String? label}) => db
      .into(db.people)
      .insert(
        PeopleCompanion.insert(
          id: '00000000-0000-0000-0000-${(100 + n).toString().padLeft(12, '0')}',
          name: label ?? 'Personne $n ($name)',
          updatedAt: _at(at),
          deviceId: name,
        ),
      );

  Future<void> editPerson(
    int n, {
    required int at,
    String? label,
    bool delete = false,
  }) =>
      (db.update(db.people)..where(
            (t) => t.id.equals(
              '00000000-0000-0000-0000-${(100 + n).toString().padLeft(12, '0')}',
            ),
          ))
          .write(
            PeopleCompanion(
              name: label == null ? const Value.absent() : Value(label),
              updatedAt: Value(_at(at)),
              deletedAt: delete ? Value(_at(at)) : const Value.absent(),
              deviceId: Value(name),
            ),
          );

  Future<List<PersonRow>> people() async => (await exporter.export()).people;
}

void main() {
  late FakeDriveClient drive;
  final devices = <_Device>[];

  _Device device(String name, {DriveClient? client, _Access? access}) {
    final d = _Device(name, client ?? drive, access: access);
    addTearDown(d.db.close);
    devices.add(d);
    return d;
  }

  setUp(() {
    _clock = _now;
    drive = FakeDriveClient();
    devices.clear();
  });

  Future<Snapshot> remote() async {
    final info = await drive.findByName(snapshotFileName);
    return Snapshot.fromBytes(drive.bytesOf(info!.id)!);
  }

  group('cycle', () {
    test('sans fichier distant : création, état mémorisé', () async {
      final a = device('a');
      await a.addPerson(1);

      expect(await a.service.sync(), SyncOutcome.synced);

      expect(drive.fileCount, 1);
      expect((await remote()).people.single.name, 'Personne 1 (a)');
      final state = await a.service.lastSync();
      final info = await drive.findByName(snapshotFileName);
      expect(state!.revision, info!.revision);
      expect(state.accountId, 'acc-1');
    });

    test(
      'fichier existant, jamais synchronisé : fusion sans confirmation',
      () async {
        final a = device('a');
        final b = device('b');
        await a.addPerson(1);
        await a.service.sync();
        await b.addPerson(2);

        expect(await b.service.sync(), SyncOutcome.synced);

        expect((await b.people()).map((p) => p.id), hasLength(2));
        expect((await remote()).people, hasLength(2));
        final info = await drive.findByName(snapshotFileName);
        expect((await b.service.lastSync())!.revision, info!.revision);
      },
    );

    test(
      'deux appareils, saisies différentes : union après deux synchros',
      () async {
        final a = device('a');
        final b = device('b');
        await a.addPerson(1);
        await b.addPerson(2);

        await a.service.sync();
        await b.service.sync();
        await a.service.sync();

        expect((await a.people()).map((p) => p.id), hasLength(2));
        expect(await a.people(), await b.people());
        expect((await remote()).people, await a.people());
      },
    );

    test('modification concurrente : la plus récente gagne partout', () async {
      final a = device('a');
      final b = device('b');
      await a.addPerson(1, label: 'Ali');
      await a.service.sync();
      await b.service.sync();

      await a.editPerson(1, at: 3, label: 'Ali (a)');
      await b.editPerson(1, at: 7, label: 'Ali (b)');
      await a.service.sync();
      await b.service.sync();
      await a.service.sync();

      expect((await a.people()).single.name, 'Ali (b)');
      expect((await b.people()).single.name, 'Ali (b)');
      expect((await remote()).people.single.name, 'Ali (b)');
    });

    test('suppression : le tombstone se propage', () async {
      final a = device('a');
      final b = device('b');
      await a.addPerson(1);
      await a.service.sync();
      await b.service.sync();

      await a.editPerson(1, at: 5, delete: true);
      await a.service.sync();
      await b.service.sync();

      expect((await b.people()).single.deletedAt, _at(5));
    });

    test('une modification plus récente ressuscite un tombstone', () async {
      final a = device('a');
      final b = device('b');
      await a.addPerson(1);
      await a.service.sync();
      await b.service.sync();

      await a.editPerson(1, at: 4, delete: true);
      await b.editPerson(1, at: 8, label: 'Revenue');
      await a.service.sync();
      await b.service.sync();
      await a.service.sync();

      expect((await a.people()).single.deletedAt, isNull);
      expect((await a.people()).single.name, 'Revenue');
    });

    test('une seconde synchro sans changement réussit', () async {
      final a = device('a');
      await a.addPerson(1);
      await a.service.sync();
      final before = await a.people();

      expect(await a.service.sync(), SyncOutcome.synced);

      expect(await a.people(), before);
      expect((await remote()).people, before);
    });
  });

  group('verrou optimiste', () {
    test('fichier modifié pendant l\'envoi : nouvel essai, succès', () async {
      final seed = device('seed');
      await seed.addPerson(1);
      await seed.service.sync();

      final racy = _RacyClient(drive, races: 2);
      final a = device('a', client: racy);
      await a.addPerson(2);

      expect(await a.service.sync(), SyncOutcome.synced);

      expect(racy.updates, 3);
      expect((await remote()).people, hasLength(2));
      expect(await a.people(), hasLength(2));
    });

    test('trois échecs de verrou : retryLater, rien ne change', () async {
      final seed = device('seed');
      await seed.addPerson(1);
      await seed.service.sync();

      final racy = _RacyClient(drive, races: 3);
      final a = device('a', client: racy);
      await a.addPerson(2);
      final before = (await a.exporter.export()).toBytes();

      expect(await a.service.sync(), SyncOutcome.retryLater);

      expect(racy.updates, 3);
      expect((await a.exporter.export()).toBytes(), before);
      expect(await a.service.lastSync(), isNull);
      expect((await remote()).people, hasLength(1));
    });

    test('une saisie faite pendant la synchro est conservée', () async {
      final seed = device('seed');
      await seed.addPerson(1);
      await seed.service.sync();

      final racy = _RacyClient(drive);
      final a = device('a', client: racy);
      racy.beforeUpdate = () => a.addPerson(9, label: 'Pendant la synchro');

      await a.service.sync();

      // Conservée en local, absente de Drive : elle partira à la synchro
      // suivante.
      expect(
        (await a.people()).map((p) => p.name),
        contains('Pendant la synchro'),
      );
      expect(
        (await remote()).people.map((p) => p.name),
        isNot(contains('Pendant la synchro')),
      );

      racy.beforeUpdate = null;
      await a.service.sync();
      expect(
        (await remote()).people.map((p) => p.name),
        contains('Pendant la synchro'),
      );
    });
  });

  group('échecs : base et état inchangés', () {
    Future<void> expectUntouched(_Device d, Future<void> Function() act) async {
      await d.addPerson(1);
      final before = (await d.exporter.export()).toBytes();
      await act();
      expect((await d.exporter.export()).toBytes(), before);
      expect(await d.service.lastSync(), isNull);
    }

    test('fichier distant illisible', () async {
      final seed = device('seed');
      await seed.addPerson(9);
      await seed.service.sync();
      final info = await drive.findByName(snapshotFileName);
      drive.modifyExternally(info!.id, Uint8List.fromList(utf8.encode('x')));
      final a = device('a');

      await expectUntouched(a, () async {
        await expectLater(
          a.service.sync(),
          throwsA(
            isA<SnapshotException>().having(
              (e) => e.failure,
              'failure',
              SnapshotFailure.invalid,
            ),
          ),
        );
      });
    });

    test('snapshot d\'une version trop récente', () async {
      final seed = device('seed');
      await seed.addPerson(9);
      await seed.service.sync();
      final info = await drive.findByName(snapshotFileName);
      final newer = jsonDecode(
        utf8.decode(drive.bytesOf(info!.id)!),
      ) as Map<String, Object?>..['schemaVersion'] = 99;
      drive.modifyExternally(
        info.id,
        Uint8List.fromList(utf8.encode(jsonEncode(newer))),
      );
      final a = device('a');

      await expectUntouched(a, () async {
        await expectLater(
          a.service.sync(),
          throwsA(
            isA<SnapshotException>().having(
              (e) => e.failure,
              'failure',
              SnapshotFailure.unsupportedVersion,
            ),
          ),
        );
      });
    });

    test('snapshot incohérent (référence cassée)', () async {
      final seed = device('seed');
      await seed.addPerson(9);
      await seed.service.sync();
      final info = await drive.findByName(snapshotFileName);
      final broken = jsonDecode(
        utf8.decode(drive.bytesOf(info!.id)!),
      ) as Map<String, Object?>;
      final data = broken['data']! as Map<String, Object?>;
      data['debts'] = [
        {
          'id': '00000000-0000-0000-0000-000000000301',
          'updatedAt': '2026-12-05T10:00:00.000Z',
          'deletedAt': null,
          'deviceId': 'x',
          'direction': 'iOwe',
          'personId': '00000000-0000-0000-0000-000000009999',
          'amountMinor': 100,
          'currency': 'XOF',
          'date': '2026-12-01',
          'dueDate': null,
          'note': null,
        },
      ];
      drive.modifyExternally(
        info.id,
        Uint8List.fromList(utf8.encode(jsonEncode(broken))),
      );
      final a = device('a');

      await expectUntouched(a, () async {
        await expectLater(a.service.sync(), throwsA(isA<SnapshotException>()));
      });
    });

    for (final failure in [
      DriveFailure.offline,
      DriveFailure.quota,
      DriveFailure.other,
    ]) {
      test('Drive : ${failure.name}', () async {
        final a = device('a');
        drive.failAlways = failure;

        await expectUntouched(a, () async {
          await expectLater(a.service.sync(), _failure(failure));
        });
      });
    }

    test("échec pendant l'envoi : rien de mémorisé", () async {
      final seed = device('seed');
      await seed.addPerson(9);
      await seed.service.sync();
      final a = device('a', client: _FailingUpdateClient(drive));

      await expectUntouched(a, () async {
        await expectLater(a.service.sync(), _failure(DriveFailure.offline));
      });
    });
  });

  group('consentement', () {
    test('accès déjà accordé : aucune fenêtre', () async {
      final a = device('a');
      await a.addPerson(1);

      await a.service.sync();

      expect(a.access.requestCalls, 0);
    });

    test('non autorisé puis accordé : un seul nouvel essai', () async {
      final a = device('a');
      await a.addPerson(1);
      drive.failNext = DriveFailure.notAuthorized;

      expect(await a.service.sync(), SyncOutcome.synced);

      expect(a.access.requestCalls, 1);
      expect(drive.fileCount, 1);
    });

    test('consentement refusé : accessDenied, rien d\'écrit', () async {
      final a = device('a', access: _Access()..consentGranted = false);
      await a.addPerson(1);
      drive.failNext = DriveFailure.notAuthorized;

      expect(await a.service.sync(), SyncOutcome.accessDenied);

      expect(a.access.requestCalls, 1);
      expect(drive.fileCount, 0);
      expect(await a.service.lastSync(), isNull);
    });

    test(
      'toujours non autorisé après consentement : l\'erreur remonte',
      () async {
        final a = device('a');
        drive.failAlways = DriveFailure.notAuthorized;

        await expectLater(
          a.service.sync(),
          _failure(DriveFailure.notAuthorized),
        );
        expect(a.access.requestCalls, 1);
      },
    );
  });

  group('mode non interactif (6.7)', () {
    test(
      "accès non accordé : accessDenied, aucune fenêtre, rien d'écrit",
      () async {
        final a = device('a');
        await a.addPerson(1);
        drive.failNext = DriveFailure.notAuthorized;

        expect(
          await a.service.sync(interactive: false),
          SyncOutcome.accessDenied,
        );

        expect(a.access.requestCalls, 0);
        expect(drive.fileCount, 0);
        expect(await a.service.lastSync(), isNull);
      },
    );

    test('accès accordé : synchro normale, aucune fenêtre', () async {
      final a = device('a');
      await a.addPerson(1);

      expect(await a.service.sync(interactive: false), SyncOutcome.synced);

      expect(a.access.requestCalls, 0);
      expect(drive.fileCount, 1);
    });

    test('les autres échecs remontent comme en mode interactif', () async {
      final a = device('a');
      drive.failAlways = DriveFailure.offline;

      await expectLater(
        a.service.sync(interactive: false),
        _failure(DriveFailure.offline),
      );
    });
  });

  group('empreinte et interrupteur (6.7)', () {
    test('mémorisée après une synchro réussie, avec le compte', () async {
      final a = device('a');
      await a.addPerson(1);
      expect(await a.store.readFingerprint('acc-1'), isNull);

      await a.service.sync();

      final saved = await a.store.readFingerprint('acc-1');
      expect(saved, snapshotFingerprint(await a.exporter.export()));
      expect(await a.store.readFingerprint('autre-compte'), isNull);
    });

    test('change quand les données locales changent', () async {
      final a = device('a');
      await a.addPerson(1);
      await a.service.sync();
      final before = await a.store.readFingerprint('acc-1');

      await a.addPerson(2);
      expect(snapshotFingerprint(await a.exporter.export()), isNot(before));

      await a.service.sync();
      expect(await a.store.readFingerprint('acc-1'), isNot(before));
    });

    test("après une synchro, le contenu local égale l'empreinte", () async {
      final a = device('a');
      final b = device('b');
      await a.addPerson(1);
      await b.addPerson(2);
      await a.service.sync();
      await b.service.sync();

      expect(
        await b.store.readFingerprint('acc-1'),
        snapshotFingerprint(await b.exporter.export()),
      );
    });

    test('non mémorisée sur échec', () async {
      final a = device('a');
      await a.addPerson(1);
      drive.failAlways = DriveFailure.offline;

      await expectLater(a.service.sync(), _failure(DriveFailure.offline));

      expect(await a.store.readFingerprint('acc-1'), isNull);
    });

    test('interrupteur : activé par défaut, coupé puis réactivé', () async {
      final a = device('a');
      expect(await a.store.isAutoSyncOff(), isFalse);

      await a.store.setAutoSyncOff(true);
      expect(await a.store.isAutoSyncOff(), isTrue);

      await a.store.setAutoSyncOff(false);
      expect(await a.store.isAutoSyncOff(), isFalse);
    });

    test(
      "l'empreinte et l'interrupteur ne partent pas dans le snapshot",
      () async {
        final a = device('a');
        await a.addPerson(1);
        await a.store.setAutoSyncOff(true);
        await a.service.sync();

        final text = String.fromCharCodes(
          drive.bytesOf((await drive.findByName(snapshotFileName))!.id)!,
        );
        expect(text, isNot(contains('sync_fingerprint')));
        expect(text, isNot(contains('auto_sync_off')));
      },
    );
  });

  group('purge des tombstones (6.9)', () {
    // Les suppressions de ces tests datent du 5 décembre 2026 : 100 jours
    // plus tard, elles sont périmées ; le jour même, elles sont récentes.
    final later = DateTime.utc(2027, 3, 15);

    Future<void> deletedPerson(_Device d, int n) async {
      await d.addPerson(n);
      await d.editPerson(n, at: 5, delete: true);
    }

    Future<List<String>> remoteIds() async =>
        (await remote()).people.map((p) => p.id).toList();

    test('périmé : absent du fichier et de la base', () async {
      final a = device('a');
      await deletedPerson(a, 1);
      await a.addPerson(2);
      _clock = later;

      await a.service.sync();

      expect(await remoteIds(), hasLength(1));
      expect((await a.people()).map((p) => p.name), ['Personne 2 (a)']);
    });

    test('récent : conservé partout', () async {
      final a = device('a');
      await deletedPerson(a, 1);

      await a.service.sync();

      expect(await remoteIds(), hasLength(1));
      expect(await a.people(), hasLength(1));
    });

    test('périmé seulement en local : retiré du fichier et du local', () async {
      final a = device('a');
      final b = device('b');
      await a.addPerson(1);
      await a.service.sync();
      await deletedPerson(b, 2);
      _clock = later;

      await b.service.sync();

      expect(await remoteIds(), hasLength(1));
      expect((await b.people()).map((p) => p.name), ['Personne 1 (a)']);
    });

    test(
      'périmé seulement dans le fichier : pas réintroduit en local',
      () async {
        final a = device('a');
        await deletedPerson(a, 1);
        await a.service.sync();
        expect(await remoteIds(), hasLength(1));
        _clock = later;
        final c = device('c');

        await c.service.sync();

        expect(await c.people(), isEmpty);
        expect(await remoteIds(), isEmpty);
      },
    );

    test('deux appareils convergent vers le même contenu purgé', () async {
      final a = device('a');
      final b = device('b');
      await deletedPerson(a, 1);
      await a.addPerson(3);
      await deletedPerson(b, 2);
      await b.addPerson(4);
      _clock = later;

      await a.service.sync();
      await b.service.sync();
      await a.service.sync();

      expect(await a.people(), await b.people());
      expect(await a.people(), hasLength(2));
      expect((await remote()).people, await a.people());
    });

    test(
      "l'empreinte porte sur le contenu purgé : pas de nouvelle synchro",
      () async {
        final a = device('a');
        await deletedPerson(a, 1);
        await a.addPerson(2);
        _clock = later;

        await a.service.sync();

        expect(
          await a.store.readFingerprint('acc-1'),
          snapshotFingerprint(await a.exporter.export()),
        );
      },
    );

    test("échec d'envoi : rien n'est purgé en local", () async {
      final seed = device('seed');
      await seed.addPerson(9);
      await seed.service.sync();
      final a = device('a', client: _FailingUpdateClient(drive));
      await deletedPerson(a, 1);
      _clock = later;

      await expectLater(a.service.sync(), _failure(DriveFailure.offline));

      expect(await a.people(), hasLength(1));
      expect(await a.service.lastSync(), isNull);
    });

    test('catégorie par défaut supprimée : tombstone conservé', () async {
      final a = device('a');
      final defaults = (await a.exporter.export()).categories
          .where((c) => c.key != null)
          .toList();
      final victim = defaults.first;
      await (a.db.update(
        a.db.categories,
      )..where((t) => t.id.equals(victim.id))).write(
        CategoriesCompanion(
          updatedAt: Value(_at(5)),
          deletedAt: Value(_at(5)),
          deviceId: const Value('a'),
        ),
      );
      _clock = later;

      await a.service.sync();

      final inFile = (await remote()).categories.firstWhere(
        (c) => c.id == victim.id,
      );
      expect(inFile.deletedAt, isNotNull);
      final inBase = (await a.exporter.export()).categories.firstWhere(
        (c) => c.id == victim.id,
      );
      expect(inBase.deletedAt, isNotNull);
    });

    test('la restauration ne purge pas, app_meta est intact', () async {
      final a = device('a');
      await deletedPerson(a, 1);
      final deviceId = await a.db.deviceId();
      final snapshot = await a.exporter.export();
      _clock = later;

      await SnapshotRestorer(a.db).apply(snapshot);

      expect(await a.people(), hasLength(1));
      expect(await a.db.deviceId(), deviceId);
    });
  });

  group('lastSync', () {
    test('ignore l\'état d\'un autre compte', () async {
      final a = device('a');
      await a.addPerson(1);
      await a.service.sync();
      final other = SyncService(
        client: drive,
        access: _Access(),
        exporter: a.exporter,
        restorer: SnapshotRestorer(a.db),
        store: a.store,
        accountId: 'acc-2',
      );

      expect(await a.service.lastSync(), isNotNull);
      expect(await other.lastSync(), isNull);
    });
  });
}

/// Fait échouer l'envoi (`update`).
class _FailingUpdateClient implements DriveClient {
  _FailingUpdateClient(this._inner);

  final FakeDriveClient _inner;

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
  }) async {
    throw const DriveException(DriveFailure.offline);
  }

  @override
  Future<void> delete(String fileId) => _inner.delete(fileId);
}
