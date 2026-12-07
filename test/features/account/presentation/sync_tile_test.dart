import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/drive/drive_access.dart';
import 'package:spendings/data/drive/drive_client.dart';
import 'package:spendings/data/drive/drive_exception.dart';
import 'package:spendings/data/drive/drive_file_info.dart';
import 'package:spendings/data/snapshot/snapshot.dart';
import 'package:spendings/data/snapshot/snapshot_exporter.dart';
import 'package:spendings/features/account/data/drive_providers.dart';
import 'package:spendings/features/account/data/google_account_providers.dart';
import 'package:spendings/features/account/domain/google_account.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

import '../../../data/drive/fake_drive_client.dart';
import '../../../helpers.dart';
import '../fake_google_account_service.dart';

const _alice = GoogleAccount(id: '1', email: 'alice@example.com');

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

void main() {
  final tile = find.byKey(const Key('syncTile'));
  final button = find.byKey(const Key('syncNowButton'));

  late FakeDriveClient drive;
  late _Access access;

  late AppDatabase db;

  Future<void> openSettings(
    WidgetTester tester, {
    FakeGoogleAccountService? account,
    Locale locale = const Locale('fr'),
    Completer<void>? gate,
    bool racing = false,
    Future<void> Function(FakeDriveClient drive)? prepareDrive,
    Future<void> Function(AppDatabase db)? prepareDb,
  }) async {
    drive = FakeDriveClient();
    access = _Access();
    if (prepareDrive != null) await prepareDrive(drive);
    final service = account ?? FakeGoogleAccountService(silentAccount: _alice);
    db = await pumpApp(
      tester,
      locale: locale,
      googleAccount: service,
      seed: (db) async {
        if (service.hasSilentAccount) {
          await SettingsRepository(db).setGoogleAccountWasConnected(true);
        }
        if (prepareDb != null) await prepareDb(db);
      },
      overrides: [
        driveClientProvider.overrideWith(
          (ref) => ref.watch(googleAccountProvider).value == null
              ? null
              : racing
              ? _RacingDrive(drive)
              : gate == null
              ? drive
              : _GatedDrive(drive, gate.future),
        ),
        driveAccessProvider.overrideWithValue(access),
      ],
    );
    await tapTab(tester, Icons.settings_outlined);
    await tester.pumpAndSettle();
  }

  testWidgets('sans compte connecté : tuile absente', (tester) async {
    await openSettings(tester, account: FakeGoogleAccountService());

    expect(tile, findsNothing);
    expect(find.byKey(const Key('restoreTile')), findsNothing);
    expect(drive.calls, 0);
  });

  testWidgets('plateforme non prise en charge : tuile absente', (tester) async {
    await openSettings(
      tester,
      account: FakeGoogleAccountService(supported: false),
    );

    expect(tile, findsNothing);
  });

  testWidgets('connecté, jamais synchronisé : bouton et sous-titre', (
    tester,
  ) async {
    await openSettings(tester);

    expect(tile, findsOneWidget);
    expect(find.text('Synchronisation'), findsOneWidget);
    expect(find.text('Jamais synchronisé'), findsOneWidget);
    expect(find.text('Synchroniser'), findsOneWidget);
    expect(
      drive.calls,
      1,
      reason: 'seule la vérification silencieuse de l’invitation',
    );
    expect(access.requestCalls, 0);
  });

  testWidgets('tap : synchro, message et date affichée', (tester) async {
    await openSettings(tester);

    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.text('Synchronisation terminée'), findsOneWidget);
    expect(find.text('Jamais synchronisé'), findsNothing);
    expect(find.textContaining('Dernière synchronisation :'), findsOneWidget);
    expect(drive.fileCount, 1);
    final info = (await drive.findByName(snapshotFileName))!;
    expect(Snapshot.fromBytes(drive.bytesOf(info.id)!).deviceId, isNotEmpty);
  });

  testWidgets('en anglais', (tester) async {
    await openSettings(tester, locale: const Locale('en'));

    expect(find.text('Sync'), findsOneWidget);
    expect(find.text('Never synced'), findsOneWidget);
    await tester.tap(find.text('Sync now'));
    await tester.pumpAndSettle();

    expect(find.text('Sync complete'), findsOneWidget);
    expect(find.textContaining('Last sync:'), findsOneWidget);
  });

  testWidgets('fichier d’un autre appareil : fusion sans confirmation', (
    tester,
  ) async {
    await openSettings(tester, prepareDb: _addLocalPerson);
    await drive.create(snapshotFileName, await _remoteBytes());

    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.text('Synchronisation terminée'), findsOneWidget);
    expect(find.textContaining('Remplacer'), findsNothing);
    final names = [for (final p in await db.select(db.people).get()) p.name];
    expect(names, unorderedEquals(['Locale', 'Awa']));
    final info = (await drive.findByName(snapshotFileName))!;
    expect(
      Snapshot.fromBytes(drive.bytesOf(info.id)!).people.map((p) => p.name),
      unorderedEquals(['Locale', 'Awa']),
    );
  });

  testWidgets('fichier modifié à chaque tentative : message, rien changé', (
    tester,
  ) async {
    await openSettings(tester, racing: true, prepareDb: _addLocalPerson);
    await drive.create(snapshotFileName, await _remoteBytes());

    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Le fichier Drive a changé pendant la synchronisation. '
        'Réessayez dans un instant.',
      ),
      findsOneWidget,
    );
    expect(find.text('Jamais synchronisé'), findsOneWidget);
    expect(
      [for (final p in await db.select(db.people).get()) p.name],
      ['Locale'],
    );
  });

  testWidgets('fichier illisible ou plus récent : message dédié', (
    tester,
  ) async {
    await openSettings(tester);
    final file = await drive.create(
      snapshotFileName,
      Uint8List.fromList(utf8.encode('pas du json')),
    );

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(
      find.text(
        "La sauvegarde Drive est illisible ou incohérente : rien n'a été "
        'modifié.',
      ),
      findsOneWidget,
    );
    ScaffoldMessenger.of(tester.element(tile)).hideCurrentSnackBar();
    await tester.pumpAndSettle();

    drive.modifyExternally(
      file.id,
      Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'schemaVersion': 99,
            'exportedAt': '2026-12-05T10:00:00.000Z',
            'deviceId': 'x',
            'data': <String, Object?>{},
          }),
        ),
      ),
    );
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(
      find.text(
        "La sauvegarde Drive vient d'une version plus récente de "
        "l'application. Mettez l'application à jour.",
      ),
      findsOneWidget,
    );
    expect(find.text('Jamais synchronisé'), findsOneWidget);
  });

  testWidgets('consentement refusé : message dédié', (tester) async {
    await openSettings(tester);
    access.consentGranted = false;
    drive.failNext = DriveFailure.notAuthorized;

    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(
      find.text("Accès à Drive refusé : rien n'a été synchronisé."),
      findsOneWidget,
    );
    expect(access.requestCalls, 1);
    expect(drive.fileCount, 0);
  });

  testWidgets('chaque erreur Drive a son message', (tester) async {
    await openSettings(tester);
    final cases = {
      DriveFailure.offline:
          'Synchronisation impossible : vérifiez votre '
          'connexion.',
      DriveFailure.quota:
          'Synchronisation impossible : limite ou espace Drive atteint.',
      DriveFailure.other: 'Synchronisation impossible. Réessayez plus tard.',
    };
    for (final entry in cases.entries) {
      drive.failNext = entry.key;
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('Jamais synchronisé'), findsOneWidget);
      expect(drive.fileCount, 0);
      ScaffoldMessenger.of(tester.element(tile)).hideCurrentSnackBar();
      await tester.pumpAndSettle();
    }
    expect(access.requestCalls, 0);
  });

  group('restauration', () {
    final restoreTile = find.byKey(const Key('restoreTile'));
    final restoreButton = find.byKey(const Key('restoreButton'));
    final restoreConfirm = find.byKey(const Key('restoreConfirm'));

    /// Snapshot d'un autre appareil, avec une personne « Awa ».
    Future<Uint8List> remoteBytes() async {
      final other = memoryDatabase();
      addTearDown(other.close);
      await other
          .into(other.people)
          .insert(
            PeopleCompanion.insert(
              id: '00000000-0000-0000-0000-0000000000aa',
              name: 'Awa',
              updatedAt: DateTime.utc(2026, 12, 3),
              deviceId: 'autre',
            ),
          );
      return (await SnapshotExporter(other).export()).toBytes();
    }

    Future<void> putRemote(FakeDriveClient drive) async {
      await drive.create(snapshotFileName, await remoteBytes());
    }

    Future<List<String>> localNames() async => [
      for (final p in await db.select(db.people).get()) p.name,
    ];

    Future<void> addLocal(AppDatabase db) => db
        .into(db.people)
        .insert(
          PeopleCompanion.insert(
            id: '00000000-0000-0000-0000-0000000000bb',
            name: 'Locale',
            updatedAt: DateTime.utc(2026, 12, 3),
            deviceId: 'local',
          ),
        );

    testWidgets('connecté sans sauvegarde : ligne neutre, aucune invitation', (
      tester,
    ) async {
      await openSettings(tester);

      expect(restoreTile, findsOneWidget);
      expect(find.text('Restaurer depuis Drive'), findsOneWidget);
      expect(
        find.text('Remplace les données de cet appareil par votre sauvegarde'),
        findsOneWidget,
      );
      expect(
        find.text('Une sauvegarde est disponible sur votre Drive'),
        findsNothing,
      );
      expect(access.requestCalls, 0);
    });

    testWidgets('appareil vide et sauvegarde trouvée : invitation', (
      tester,
    ) async {
      await openSettings(tester, prepareDrive: putRemote);

      expect(
        find.text('Une sauvegarde est disponible sur votre Drive'),
        findsOneWidget,
      );
      expect(access.requestCalls, 0, reason: 'jamais de fenêtre sans geste');
    });

    testWidgets('invitation absente quand l\u2019appareil a des données', (
      tester,
    ) async {
      await openSettings(tester, prepareDrive: putRemote, prepareDb: addLocal);

      expect(
        find.text('Une sauvegarde est disponible sur votre Drive'),
        findsNothing,
      );
      expect(restoreButton, findsOneWidget);
    });

    testWidgets('appareil vide : restauration sans confirmation', (
      tester,
    ) async {
      await openSettings(tester, prepareDrive: putRemote);

      await tester.tap(restoreButton);
      await tester.pumpAndSettle();

      expect(find.text('Restauration terminée'), findsOneWidget);
      expect(await localNames(), ['Awa']);
      expect(
        find.text('Une sauvegarde est disponible sur votre Drive'),
        findsNothing,
      );
      expect(find.textContaining('Dernière synchronisation :'), findsOneWidget);
    });

    testWidgets('données locales : confirmation, refus = rien de changé', (
      tester,
    ) async {
      await openSettings(tester, prepareDrive: putRemote, prepareDb: addLocal);

      await tester.tap(restoreButton);
      await tester.pumpAndSettle();
      expect(
        find.text('Remplacer les données de cet appareil ?'),
        findsOneWidget,
      );
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();

      expect(await localNames(), ['Locale']);
      expect(find.text('Restauration terminée'), findsNothing);
    });

    testWidgets('données locales : confirmation acceptée', (tester) async {
      await openSettings(tester, prepareDrive: putRemote, prepareDb: addLocal);

      await tester.tap(restoreButton);
      await tester.pumpAndSettle();
      await tester.tap(restoreConfirm);
      await tester.pumpAndSettle();

      expect(find.text('Restauration terminée'), findsOneWidget);
      expect(await localNames(), ['Awa']);
    });

    testWidgets('aucune sauvegarde sur Drive', (tester) async {
      await openSettings(tester);

      await tester.tap(restoreButton);
      await tester.pumpAndSettle();

      expect(
        find.text('Aucune sauvegarde trouvée sur votre Drive.'),
        findsOneWidget,
      );
    });

    testWidgets('consentement refusé : message dédié, base inchangée', (
      tester,
    ) async {
      await openSettings(tester, prepareDrive: putRemote);
      access.consentGranted = false;
      drive.failNext = DriveFailure.notAuthorized;

      await tester.tap(restoreButton);
      await tester.pumpAndSettle();

      expect(find.textContaining('Accès à Drive refusé'), findsOneWidget);
      expect(access.requestCalls, 1);
      expect(await localNames(), isEmpty);
    });

    testWidgets('fichier illisible ou plus récent : message dédié', (
      tester,
    ) async {
      await openSettings(tester, prepareDrive: putRemote);
      final info = (await drive.findByName(snapshotFileName))!;

      drive.modifyExternally(info.id, Uint8List.fromList(utf8.encode('x')));
      await tester.tap(restoreButton);
      await tester.pumpAndSettle();
      expect(
        find.text(
          "La sauvegarde est illisible ou incohérente : rien n'a été modifié.",
        ),
        findsOneWidget,
      );

      final document =
          jsonDecode(utf8.decode(await remoteBytes())) as Map<String, Object?>;
      drive.modifyExternally(
        info.id,
        Uint8List.fromList(
          utf8.encode(jsonEncode({...document, 'schemaVersion': 2})),
        ),
      );
      ScaffoldMessenger.of(tester.element(tile)).hideCurrentSnackBar();
      await tester.pumpAndSettle();
      await tester.tap(restoreButton);
      await tester.pumpAndSettle();
      expect(find.textContaining('version plus récente'), findsOneWidget);
      expect(await localNames(), isEmpty);
    });

    testWidgets('chaque erreur Drive a son message', (tester) async {
      await openSettings(tester, prepareDrive: putRemote);
      final cases = {
        DriveFailure.offline:
            'Restauration impossible : vérifiez votre connexion.',
        DriveFailure.quota: 'Restauration impossible : limite Drive atteinte.',
        DriveFailure.other: 'Restauration impossible. Réessayez plus tard.',
      };
      for (final entry in cases.entries) {
        drive.failNext = entry.key;
        await tester.tap(restoreButton);
        await tester.pumpAndSettle();
        expect(find.text(entry.value), findsOneWidget);
        expect(await localNames(), isEmpty);
        ScaffoldMessenger.of(tester.element(tile)).hideCurrentSnackBar();
        await tester.pumpAndSettle();
      }
      expect(access.requestCalls, 0);
    });

    testWidgets('en anglais', (tester) async {
      await openSettings(
        tester,
        locale: const Locale('en'),
        prepareDrive: putRemote,
      );

      expect(find.text('Restore from Drive'), findsOneWidget);
      expect(find.text('A backup is available in your Drive'), findsOneWidget);
      await tester.tap(find.text('Restore'));
      await tester.pumpAndSettle();

      expect(find.text('Restore complete'), findsOneWidget);
    });
  });

  testWidgets('pendant la synchro : indicateur, pas de second bouton', (
    tester,
  ) async {
    final gate = Completer<void>();
    await openSettings(tester, gate: gate);

    await tester.tap(button);
    await tester.pump();

    expect(find.text('Synchronisation en cours…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(button, findsNothing);

    gate.complete();
    await tester.pumpAndSettle();

    expect(button, findsOneWidget);
    expect(find.text('Synchronisation terminée'), findsOneWidget);
    expect(drive.fileCount, 1);
    expect(
      drive.calls,
      4,
      reason:
          'invitation silencieuse + recherche + création + nouvelle '
          'vérification de l’invitation',
    );
  });
}

/// Client dont la recherche attend [gate], pour observer l'état « en cours ».
class _GatedDrive implements DriveClient {
  _GatedDrive(this._inner, this._gate);

  final FakeDriveClient _inner;
  final Future<void> _gate;

  @override
  Future<DriveFileInfo?> findByName(String name) async {
    await _gate;
    return _inner.findByName(name);
  }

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
  }) => _inner.update(fileId, bytes, expectedRevision: expectedRevision);

  @override
  Future<void> delete(String fileId) => _inner.delete(fileId);
}

Future<Uint8List> _remoteBytes() async {
  final other = memoryDatabase();
  addTearDown(other.close);
  await _addPerson(other, 'Awa', id: '00000000-0000-0000-0000-0000000000aa');
  return (await SnapshotExporter(other).export()).toBytes();
}

Future<void> _addPerson(AppDatabase db, String name, {String? id}) => db
    .into(db.people)
    .insert(
      PeopleCompanion.insert(
        id: id ?? '00000000-0000-0000-0000-0000000000bb',
        name: name,
        updatedAt: DateTime.utc(2026, 12, 3),
        deviceId: 'local',
      ),
    );

Future<void> _addLocalPerson(AppDatabase db) => _addPerson(db, 'Locale');

/// Client dont l'envoi trouve toujours le fichier modifié ailleurs.
class _RacingDrive implements DriveClient {
  _RacingDrive(this._inner);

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
  }) async => throw const DriveException(DriveFailure.modifiedElsewhere);

  @override
  Future<void> delete(String fileId) => _inner.delete(fileId);
}
