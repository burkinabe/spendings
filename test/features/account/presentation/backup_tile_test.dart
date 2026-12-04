import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spendings/data/drive/drive_access.dart';
import 'package:spendings/data/drive/drive_client.dart';
import 'package:spendings/data/drive/drive_exception.dart';
import 'package:spendings/data/drive/drive_file_info.dart';
import 'package:spendings/data/snapshot/snapshot.dart';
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
  final tile = find.byKey(const Key('backupTile'));
  final button = find.byKey(const Key('backupNowButton'));
  final confirm = find.byKey(const Key('backupOverwriteConfirm'));

  late FakeDriveClient drive;
  late _Access access;

  Future<void> openSettings(
    WidgetTester tester, {
    FakeGoogleAccountService? account,
    Locale locale = const Locale('fr'),
    Completer<void>? gate,
  }) async {
    drive = FakeDriveClient();
    access = _Access();
    final service = account ?? FakeGoogleAccountService(silentAccount: _alice);
    await pumpApp(
      tester,
      locale: locale,
      googleAccount: service,
      seed: service.hasSilentAccount
          ? (db) => SettingsRepository(db).setGoogleAccountWasConnected(true)
          : null,
      overrides: [
        driveClientProvider.overrideWith(
          (ref) => ref.watch(googleAccountProvider).value == null
              ? null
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
    expect(drive.calls, 0);
  });

  testWidgets('plateforme non prise en charge : tuile absente', (tester) async {
    await openSettings(
      tester,
      account: FakeGoogleAccountService(supported: false),
    );

    expect(tile, findsNothing);
  });

  testWidgets('connecté, jamais sauvegardé : bouton et sous-titre', (
    tester,
  ) async {
    await openSettings(tester);

    expect(tile, findsOneWidget);
    expect(find.text('Sauvegarde'), findsOneWidget);
    expect(find.text('Jamais sauvegardé'), findsOneWidget);
    expect(find.text('Sauvegarder maintenant'), findsOneWidget);
    expect(drive.calls, 0, reason: 'aucun appel Drive sans geste');
    expect(access.requestCalls, 0);
  });

  testWidgets('tap : sauvegarde, message et date affichée', (tester) async {
    await openSettings(tester);

    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.text('Sauvegarde terminée'), findsOneWidget);
    expect(find.text('Jamais sauvegardé'), findsNothing);
    expect(find.textContaining('Dernière sauvegarde :'), findsOneWidget);
    expect(drive.fileCount, 1);
    final info = (await drive.findByName(snapshotFileName))!;
    expect(Snapshot.fromBytes(drive.bytesOf(info.id)!).deviceId, isNotEmpty);
  });

  testWidgets('en anglais', (tester) async {
    await openSettings(tester, locale: const Locale('en'));

    expect(find.text('Backup'), findsOneWidget);
    expect(find.text('Never backed up'), findsOneWidget);
    await tester.tap(find.text('Back up now'));
    await tester.pumpAndSettle();

    expect(find.text('Backup complete'), findsOneWidget);
    expect(find.textContaining('Last backup:'), findsOneWidget);
  });

  testWidgets('fichier existant d\'un autre appareil : confirmation, '
      'refus = rien d\'écrit', (tester) async {
    await openSettings(tester);
    await drive.create(snapshotFileName, Uint8List.fromList(utf8.encode('{}')));

    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.text('Remplacer la sauvegarde existante ?'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();

    expect(find.text('Jamais sauvegardé'), findsOneWidget);
    final info = (await drive.findByName(snapshotFileName))!;
    expect(utf8.decode(drive.bytesOf(info.id)!), '{}');
    expect(find.text('Sauvegarde terminée'), findsNothing);
  });

  testWidgets('confirmation acceptée : le fichier est remplacé', (
    tester,
  ) async {
    await openSettings(tester);
    await drive.create(snapshotFileName, Uint8List.fromList(utf8.encode('{}')));

    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();

    expect(find.text('Sauvegarde terminée'), findsOneWidget);
    final info = (await drive.findByName(snapshotFileName))!;
    expect(Snapshot.fromBytes(drive.bytesOf(info.id)!).people, isEmpty);
  });

  testWidgets('consentement refusé : message dédié', (tester) async {
    await openSettings(tester);
    access.consentGranted = false;
    drive.failNext = DriveFailure.notAuthorized;

    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(
      find.text('Accès à Drive refusé : la sauvegarde n\'a pas été faite.'),
      findsOneWidget,
    );
    expect(access.requestCalls, 1);
    expect(drive.fileCount, 0);
  });

  testWidgets('chaque erreur Drive a son message', (tester) async {
    await openSettings(tester);
    final cases = {
      DriveFailure.offline: 'Sauvegarde impossible : vérifiez votre connexion.',
      DriveFailure.quota:
          'Sauvegarde impossible : limite ou espace Drive atteint.',
      DriveFailure.other: 'Sauvegarde impossible. Réessayez plus tard.',
    };
    for (final entry in cases.entries) {
      drive.failNext = entry.key;
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('Jamais sauvegardé'), findsOneWidget);
      expect(drive.fileCount, 0);
      ScaffoldMessenger.of(tester.element(tile)).hideCurrentSnackBar();
      await tester.pumpAndSettle();
    }
    expect(access.requestCalls, 0);
  });

  testWidgets('pendant l’envoi : indicateur, pas de second bouton', (
    tester,
  ) async {
    final gate = Completer<void>();
    await openSettings(tester, gate: gate);

    await tester.tap(button);
    await tester.pump();

    expect(find.text('Sauvegarde en cours…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(button, findsNothing);

    gate.complete();
    await tester.pumpAndSettle();

    expect(button, findsOneWidget);
    expect(find.text('Sauvegarde terminée'), findsOneWidget);
    expect(drive.fileCount, 1);
    expect(
      drive.calls,
      2,
      reason: 'une seule sauvegarde : recherche + création',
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
