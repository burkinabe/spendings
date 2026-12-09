import 'dart:io';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spendings/app/app.dart';
import 'package:spendings/core/clock.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/database/database_providers.dart';
import 'package:spendings/features/account/data/connectivity_monitor.dart';
import 'package:spendings/features/account/data/google_account_providers.dart';
import 'package:spendings/features/account/data/google_account_service.dart';
import 'package:spendings/features/app_lock/data/app_authenticator.dart';
import 'package:spendings/features/app_lock/data/secure_window.dart';
import 'package:spendings/features/export/data/file_sharer.dart';
import 'package:spendings/features/mobile_money/data/mobile_money_sms_providers.dart';
import 'package:spendings/features/mobile_money/data/native_sms_channel.dart';
import 'package:spendings/features/mobile_money/data/sms_permission_service.dart';
import 'package:spendings/features/reminders/data/reminder_scheduler.dart';

import 'features/account/fake_connectivity_monitor.dart';
import 'features/account/fake_google_account_service.dart';
import 'features/export/fake_file_sharer.dart';
import 'features/mobile_money/fake_native_sms_channel.dart';
import 'features/mobile_money/fake_sms_permission_service.dart';

/// Date fixe utilisée par les tests : samedi 28 novembre 2026, 10 h.
final testNow = DateTime(2026, 11, 28, 10);

/// Base en mémoire adaptée aux tests de widgets (flux fermés sans minuterie).
AppDatabase memoryDatabase() => AppDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

/// Ferme [db] à la fin du test, **après** avoir démonté l'application.
///
/// Après un test en échec, l'arbre de widgets est encore monté quand les
/// `tearDown` s'exécutent : ses flux Drift restent abonnés, et `db.close()`
/// attend des requêtes que l'horloge simulée de `testWidgets` ne fait plus
/// avancer. Sans ce démontage, chaque échec bloquait les tests suivants du
/// fichier pendant plusieurs minutes.
void closeAfterUnmount(WidgetTester tester, AppDatabase db) {
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await db.close();
  });
}

/// Lance l'application complète, en français par défaut, à la date [testNow],
/// sur une base en mémoire neuve (fermée à la fin du test), et la renvoie.
///
/// Les permissions SMS passent par [smsPermissions] (par défaut un faux
/// service, permission refusée) : jamais par le vrai plugin. [smsAvailable]
/// simule Android (vrai) ou une autre plateforme (faux). Le récepteur natif
/// passe par [nativeSms] (par défaut un faux, file vide). Le compte Google
/// passe par [googleAccount] (par défaut un faux non pris en charge : la
/// tuile est alors absente des Réglages). [overrides] s'ajoute aux
/// remplacements ci-dessus.
/// Dossier d'export des tests qui n'en fournissent pas : jamais le dossier
/// temporaire du système lui-même, que le nettoyage viderait.
Directory? exportFallback;

Future<AppDatabase> pumpApp(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
  DateTime Function()? clock,
  SmsPermissionService? smsPermissions,
  bool smsAvailable = true,
  NativeSmsChannel? nativeSms,
  GoogleAccountService? googleAccount,
  ConnectivityMonitor? connectivity,
  ReminderScheduler? reminderScheduler,
  AppAuthenticator? appAuthenticator,
  SecureWindow? secureWindow,
  FileSharer? fileSharer,
  Directory? exportDirectory,
  Future<void> Function(AppDatabase db)? seed,
  List<Override> overrides = const [],
}) async {
  final db = memoryDatabase();
  closeAfterUnmount(tester, db);
  // Base préparée avant le démarrage (réglages déjà enregistrés…).
  if (seed != null) await seed(db);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(clock ?? () => testNow),
        appDatabaseProvider.overrideWithValue(db),
        smsPermissionServiceProvider.overrideWithValue(
          smsPermissions ?? FakeSmsPermissionService(),
        ),
        mobileMoneySmsAvailableProvider.overrideWithValue(smsAvailable),
        nativeSmsChannelProvider.overrideWithValue(
          nativeSms ?? FakeNativeSmsChannel(),
        ),
        googleAccountServiceProvider.overrideWithValue(
          googleAccount ?? FakeGoogleAccountService(supported: false),
        ),
        // Jamais le vrai plugin réseau dans les tests (étape 6.7).
        connectivityMonitorProvider.overrideWithValue(
          connectivity ?? FakeConnectivityMonitor(),
        ),
        // Jamais le vrai plugin de notifications dans les tests (étape 7.2).
        reminderSchedulerProvider.overrideWithValue(
          reminderScheduler ?? const UnsupportedReminderScheduler(),
        ),
        // Jamais le vrai plugin local_auth ni le canal natif dans les tests
        // (étape 7.5).
        appAuthenticatorProvider.overrideWithValue(
          appAuthenticator ?? const UnsupportedAppAuthenticator(),
        ),
        secureWindowProvider.overrideWithValue(
          secureWindow ?? const NoSecureWindow(),
        ),
        // Jamais le vrai partage ni path_provider dans les tests (étape 7.3).
        fileSharerProvider.overrideWithValue(fileSharer ?? FakeFileSharer()),
        exportDirectoryProvider.overrideWithValue(() async {
          final directory =
              exportDirectory ??
              (exportFallback ??= Directory.systemTemp.createTempSync(
                'spendings_export_',
              ));
          return directory;
        }),
        ...overrides,
      ],
      child: SpendingsApp(locale: locale),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

Finder appBarTitle(String title) => find.widgetWithText(AppBar, title);

/// Appuie sur l'onglet dont l'icône (non sélectionnée) est [icon].
Future<void> tapTab(WidgetTester tester, IconData icon) async {
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.byIcon(icon),
    ),
  );
  await tester.pumpAndSettle();
}
