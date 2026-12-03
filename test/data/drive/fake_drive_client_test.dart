import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/data/drive/drive_exception.dart';
import 'package:spendings/data/drive/drive_file_info.dart';

import 'fake_drive_client.dart';

Uint8List _bytes(String text) => Uint8List.fromList(utf8.encode(text));

Matcher _failure(DriveFailure failure) =>
    throwsA(isA<DriveException>().having((e) => e.failure, 'failure', failure));

void main() {
  group('FakeDriveClient', () {
    late FakeDriveClient drive;

    setUp(() => drive = FakeDriveClient());

    test('findByName : rien tant que le fichier n\'existe pas', () async {
      expect(await drive.findByName('a.json'), isNull);
    });

    test('create puis findByName et read', () async {
      final created = await drive.create('a.json', _bytes('{"a":1}'));

      expect(created.name, 'a.json');
      expect(created.revision, isNotEmpty);
      expect(created.size, 7);
      expect(await drive.findByName('a.json'), created);
      expect(utf8.decode(await drive.read(created.id)), '{"a":1}');
    });

    test('update change le contenu et change la révision', () async {
      final created = await drive.create('a.json', _bytes('v1'));
      final updated = await drive.update(created.id, _bytes('version 2'));

      expect(updated.revision, isNot(created.revision));
      expect(updated.size, 9);
      expect(utf8.decode(await drive.read(created.id)), 'version 2');
    });

    test('update avec la bonne expectedRevision réussit', () async {
      final created = await drive.create('a.json', _bytes('v1'));
      final updated = await drive.update(
        created.id,
        _bytes('v2'),
        expectedRevision: created.revision,
      );
      expect(updated.revision, isNot(created.revision));
    });

    test('update avec une révision périmée : modifié ailleurs', () async {
      final created = await drive.create('a.json', _bytes('v1'));
      drive.modifyExternally(created.id, _bytes('autre appareil'));

      await expectLater(
        drive.update(
          created.id,
          _bytes('v2'),
          expectedRevision: created.revision,
        ),
        _failure(DriveFailure.modifiedElsewhere),
      );
      expect(utf8.decode(drive.bytesOf(created.id)!), 'autre appareil');
    });

    test('fichier inconnu : introuvable', () async {
      await expectLater(drive.read('nope'), _failure(DriveFailure.notFound));
      await expectLater(
        drive.update('nope', _bytes('x')),
        _failure(DriveFailure.notFound),
      );
      await expectLater(drive.delete('nope'), _failure(DriveFailure.notFound));
    });

    test('delete supprime le fichier', () async {
      final created = await drive.create('a.json', _bytes('v1'));
      await drive.delete(created.id);

      expect(await drive.findByName('a.json'), isNull);
      expect(drive.fileCount, 0);
    });

    test('doublons : findByName renvoie le plus récent', () async {
      var now = DateTime.utc(2026, 12, 3, 10);
      drive = FakeDriveClient(clock: () => now);
      await drive.create('a.json', _bytes('ancien'));
      now = DateTime.utc(2026, 12, 3, 11);
      final recent = await drive.create('a.json', _bytes('récent'));

      expect((await drive.findByName('a.json'))!.id, recent.id);
    });

    test('failNext échoue une seule fois, failAlways à chaque appel', () async {
      drive.failNext = DriveFailure.offline;
      await expectLater(
        drive.findByName('a.json'),
        _failure(DriveFailure.offline),
      );
      expect(await drive.findByName('a.json'), isNull);

      drive.failAlways = DriveFailure.quota;
      await expectLater(
        drive.findByName('a.json'),
        _failure(DriveFailure.quota),
      );
      await expectLater(
        drive.create('a.json', _bytes('x')),
        _failure(DriveFailure.quota),
      );
      expect(drive.fileCount, 0);
    });

    test('le contenu lu est une copie', () async {
      final created = await drive.create('a.json', _bytes('abc'));
      final read = await drive.read(created.id);
      read[0] = 0;

      expect(utf8.decode(await drive.read(created.id)), 'abc');
    });
  });

  test('DriveFileInfo : égalité par valeur', () {
    final a = DriveFileInfo(
      id: '1',
      name: 'a',
      modifiedTime: DateTime.utc(2026),
      revision: 'r1',
      size: 2,
    );
    final b = DriveFileInfo(
      id: '1',
      name: 'a',
      modifiedTime: DateTime.utc(2026),
      revision: 'r1',
      size: 2,
    );
    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });
}
