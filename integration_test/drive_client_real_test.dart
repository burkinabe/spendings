// Essai réel du client Drive (étape 6.1, D8). MANUEL, exclu de la CI.
//
// Lancer sur un appareil Android avec un compte Google de test :
//   flutter test integration_test/drive_client_real_test.dart -d <appareil>
//
// Deux gestes sont attendus sur l'appareil : choisir le compte, puis
// accepter l'accès au dossier caché de l'application. Seul le fichier
// `spendings-drive-test.json` de l'appDataFolder est touché, et il est
// supprimé à la fin.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spendings/data/drive/drive_access.dart';
import 'package:spendings/data/drive/drive_exception.dart';
import 'package:spendings/data/drive/google_drive_client.dart';
import 'package:spendings/features/account/data/plugin_google_account_service.dart';

const _testFile = 'spendings-drive-test.json';

Uint8List _bytes(String text) => Uint8List.fromList(utf8.encode(text));

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('cycle complet sur le vrai Drive', (tester) async {
    final service = PluginGoogleAccountService();
    await service.signIn(); // geste 1 : choisir le compte
    final access = DriveAccess(() => service.driveAuthorization);
    expect(await access.requestAccess(), isTrue); // geste 2 : consentement

    final client = GoogleDriveClient(access: access);

    // Nettoyage d'un éventuel reste d'un essai précédent.
    final leftover = await client.findByName(_testFile);
    if (leftover != null) await client.delete(leftover.id);

    expect(await client.findByName(_testFile), isNull);

    final created = await client.create(_testFile, _bytes('{"v":1}'));
    expect(created.name, _testFile);
    expect(created.version, greaterThan(0));

    final found = await client.findByName(_testFile);
    expect(found?.id, created.id);
    expect(utf8.decode(await client.read(created.id)), '{"v":1}');

    final updated = await client.update(
      created.id,
      _bytes('{"v":2}'),
      expectedVersion: created.version,
    );
    expect(updated.version, greaterThan(created.version));
    expect(utf8.decode(await client.read(created.id)), '{"v":2}');

    // Version périmée : « modifié ailleurs », rien n'est écrit.
    await expectLater(
      client.update(
        created.id,
        _bytes('{"v":3}'),
        expectedVersion: created.version,
      ),
      throwsA(
        isA<DriveException>().having(
          (e) => e.failure,
          'failure',
          DriveFailure.modifiedElsewhere,
        ),
      ),
    );
    expect(utf8.decode(await client.read(created.id)), '{"v":2}');

    await client.delete(created.id);
    expect(await client.findByName(_testFile), isNull);

    await expectLater(
      client.read(created.id),
      throwsA(
        isA<DriveException>().having(
          (e) => e.failure,
          'failure',
          DriveFailure.notFound,
        ),
      ),
    );
  }, timeout: const Timeout(Duration(minutes: 5)));
}
