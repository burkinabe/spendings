import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/database/database_providers.dart';
import 'package:spendings/data/drive/drive_access.dart';
import 'package:spendings/data/drive/drive_exception.dart';
import 'package:spendings/features/account/data/backup_service.dart';
import 'package:spendings/features/account/data/drive_providers.dart';
import 'package:spendings/features/account/data/google_account_providers.dart';
import 'package:spendings/features/account/data/restore_service.dart';
import 'package:spendings/features/account/data/sync_service.dart';
import 'package:spendings/features/account/domain/google_account.dart';

import '../../helpers.dart';
import 'fake_google_account_service.dart';

const _alice = GoogleAccount(id: '1', email: 'alice@example.com');

class _Backend implements DriveAuthorizationBackend {
  _Backend({this.token = 'tok-1', this.promptToken = 'tok-ui'});

  final String? token;
  final String? promptToken;
  int promptCalls = 0;

  @override
  Future<String?> tokenWithoutPrompt() async => token;

  @override
  Future<String?> tokenWithPrompt() async {
    promptCalls++;
    return promptToken;
  }

  @override
  Future<void> clearToken(String token) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.BaseRequest> requests;

  ProviderContainer containerWith(
    FakeGoogleAccountService service, {
    AppDatabase? database,
  }) {
    requests = [];
    final db = database ?? memoryDatabase();
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        googleAccountServiceProvider.overrideWithValue(service),
        appDatabaseProvider.overrideWithValue(db),
        driveHttpClientProvider.overrideWithValue(
          MockClient((request) async {
            requests.add(request);
            return http.Response(
              jsonEncode(
                request.method == 'GET'
                    ? {'files': <Object>[]}
                    : {
                        'id': 'f1',
                        'name': 'spendings-snapshot.json',
                        'modifiedTime': '2026-12-04T09:00:00.000Z',
                        'headRevisionId': 'rev-1',
                        'size': '10',
                      },
              ),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(googleAccountProvider, (_, _) {});
    return container;
  }

  Future<void> settle() async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('sans compte connecté : pas de client Drive, aucune requête', () async {
    final container = containerWith(FakeGoogleAccountService());
    await settle();

    expect(container.read(driveClientProvider), isNull);
    expect(requests, isEmpty);
  });

  test('plateforme sans connexion Google : pas de client Drive', () async {
    final container = containerWith(FakeGoogleAccountService(supported: false));
    await settle();

    expect(container.read(driveClientProvider), isNull);
  });

  test('compte connecté : client Drive qui utilise son jeton', () async {
    final service = FakeGoogleAccountService(signInResult: _alice)
      ..backend = _Backend();
    final container = containerWith(service);
    await settle();
    await service.signIn();
    await settle();

    final client = container.read(driveClientProvider);
    expect(client, isNotNull);
    expect(await client!.findByName('a.json'), isNull);
    final request = requests.single;
    expect(request.headers['Authorization'], 'Bearer tok-1');
    expect(request.url.queryParameters['spaces'], 'appDataFolder');
  });

  test('compte connecté mais scope non accordé : non autorisé, '
      'aucune requête ni fenêtre', () async {
    final backend = _Backend(token: null);
    final service = FakeGoogleAccountService(signInResult: _alice)
      ..backend = backend;
    final container = containerWith(service);
    await settle();
    await service.signIn();
    await settle();

    await expectLater(
      container.read(driveClientProvider)!.findByName('a.json'),
      throwsA(
        isA<DriveException>().having(
          (e) => e.failure,
          'failure',
          DriveFailure.notAuthorized,
        ),
      ),
    );
    expect(requests, isEmpty);
    expect(backend.promptCalls, 0);
  });

  test('déconnexion : le client Drive disparaît', () async {
    final service = FakeGoogleAccountService(signInResult: _alice)
      ..backend = _Backend();
    final container = containerWith(service);
    await settle();
    await service.signIn();
    await settle();
    expect(container.read(driveClientProvider), isNotNull);

    await service.signOut();
    await settle();

    expect(container.read(driveClientProvider), isNull);
  });

  test('requestAccess : seul chemin qui ouvre le consentement', () async {
    final backend = _Backend();
    final service = FakeGoogleAccountService(signInResult: _alice)
      ..backend = backend;
    final container = containerWith(service);
    await settle();

    // Sans compte : rien demandé.
    expect(await container.read(driveAccessProvider).requestAccess(), isFalse);
    expect(backend.promptCalls, 0);

    await service.signIn();
    await settle();
    await container.read(driveClientProvider)!.findByName('a.json');
    expect(backend.promptCalls, 0);

    expect(await container.read(driveAccessProvider).requestAccess(), isTrue);
    expect(backend.promptCalls, 1);
  });

  group('backupServiceProvider', () {
    test('sans compte : null', () async {
      final container = containerWith(FakeGoogleAccountService());
      await settle();

      expect(container.read(backupServiceProvider), isNull);
    });

    test('compte connecté : service lié au compte', () async {
      final service = FakeGoogleAccountService(signInResult: _alice)
        ..backend = _Backend();
      final container = containerWith(service);
      await settle();
      await service.signIn();
      await settle();

      final backup = container.read(backupServiceProvider);
      expect(backup, isNotNull);
      expect(await backup!.lastBackup(), isNull);
      expect(await backup.backup(), BackupOutcome.saved);
      expect((await backup.lastBackup())!.accountId, _alice.id);
      expect(requests.map((r) => r.method), contains('POST'));
    });

    test(
      'consentement refusé : accès refusé, aucune requête envoyée',
      () async {
        final backend = _Backend(token: null, promptToken: null);
        final service = FakeGoogleAccountService(signInResult: _alice)
          ..backend = backend;
        final container = containerWith(service);
        await settle();
        await service.signIn();
        await settle();

        expect(
          await container.read(backupServiceProvider)!.backup(),
          BackupOutcome.accessDenied,
        );
        expect(backend.promptCalls, 1);
        expect(requests, isEmpty);
      },
    );

    test('déconnexion : le service disparaît', () async {
      final service = FakeGoogleAccountService(signInResult: _alice)
        ..backend = _Backend();
      final container = containerWith(service);
      await settle();
      await service.signIn();
      await settle();
      expect(container.read(backupServiceProvider), isNotNull);

      await service.signOut();
      await settle();

      expect(container.read(backupServiceProvider), isNull);
    });
  });

  group('restoreServiceProvider', () {
    test('sans compte : null, aucune invitation', () async {
      final container = containerWith(FakeGoogleAccountService());
      await settle();

      expect(container.read(restoreServiceProvider), isNull);
      expect(await container.read(restoreAvailableProvider.future), isFalse);
      expect(requests, isEmpty);
    });

    test(
      'compte connecté : service ; invitation silencieuse sans jeton',
      () async {
        final backend = _Backend(token: null);
        final service = FakeGoogleAccountService(signInResult: _alice)
          ..backend = backend;
        final container = containerWith(service);
        await settle();
        await service.signIn();
        await settle();

        expect(container.read(restoreServiceProvider), isA<RestoreService>());
        expect(await container.read(restoreAvailableProvider.future), isFalse);
        expect(backend.promptCalls, 0);
        expect(requests, isEmpty);
      },
    );

    test(
      'compte connecté et jeton déjà accordé : sauvegarde absente',
      () async {
        final service = FakeGoogleAccountService(signInResult: _alice)
          ..backend = _Backend();
        final container = containerWith(service);
        await settle();
        await service.signIn();
        await settle();

        // Le faux HTTP répond « aucun fichier » : pas d'invitation.
        expect(await container.read(restoreAvailableProvider.future), isFalse);
        expect(requests.single.method, 'GET');
      },
    );

    test('déconnexion : le service disparaît', () async {
      final service = FakeGoogleAccountService(signInResult: _alice)
        ..backend = _Backend();
      final container = containerWith(service);
      await settle();
      await service.signIn();
      await settle();
      expect(container.read(restoreServiceProvider), isNotNull);

      await service.signOut();
      await settle();

      expect(container.read(restoreServiceProvider), isNull);
    });
  });

  group('syncServiceProvider', () {
    test('sans compte : null, aucune dernière synchro', () async {
      final container = containerWith(FakeGoogleAccountService());
      await settle();

      expect(container.read(syncServiceProvider), isNull);
      expect(await container.read(syncLastProvider.future), isNull);
      expect(requests, isEmpty);
    });

    test('compte connecté : service, sans appel réseau', () async {
      final backend = _Backend(token: null);
      final service = FakeGoogleAccountService(signInResult: _alice)
        ..backend = backend;
      final container = containerWith(service);
      await settle();
      await service.signIn();
      await settle();

      expect(container.read(syncServiceProvider), isA<SyncService>());
      expect(await container.read(syncLastProvider.future), isNull);
      expect(backend.promptCalls, 0);
      expect(requests, isEmpty);
    });

    test('déconnexion : le service disparaît', () async {
      final service = FakeGoogleAccountService(signInResult: _alice)
        ..backend = _Backend();
      final container = containerWith(service);
      await settle();
      await service.signIn();
      await settle();
      expect(container.read(syncServiceProvider), isNotNull);

      await service.signOut();
      await settle();

      expect(container.read(syncServiceProvider), isNull);
    });
  });
}
