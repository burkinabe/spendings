import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/mobile_money/data/sms_permission_service.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';
import 'package:spendings/features/mobile_money/presentation/mobile_money_sms_screen.dart';
import 'package:spendings/features/mobile_money/presentation/sms_history_import_screen.dart';
import 'package:spendings/features/mobile_money/presentation/sms_inbox_screen.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

import '../../../helpers.dart';
import '../fake_native_sms_channel.dart';
import '../fake_sms_permission_service.dart';
import '../fixture_cases.dart';

void main() {
  final orange = FixtureFile.load(
    orangeFixturesPath,
    MobileMoneyOperator.orangeMoney,
  );
  final recognised = orange.cases.where((c) => c.expectedJson != null).toList();

  late FakeNativeSmsChannel channel;
  late FakeSmsPermissionService permissions;
  var nextId = 1;

  setUp(() {
    channel = FakeNativeSmsChannel();
    permissions = FakeSmsPermissionService(
      current: SmsPermissionStatus.granted,
    );
    nextId = 1;
  });

  /// SMS de la boîte de réception, [daysAgo] jours avant [testNow].
  void inbox(FixtureCase c, {int daysAgo = 1}) => channel.inbox.add(
    FakeInboxRow(
      nextId++,
      c.sender,
      c.body,
      testNow.subtract(Duration(days: daysAgo)),
    ),
  );

  Future<AppDatabase> start(
    WidgetTester tester, {
    bool enabled = true,
    bool smsAvailable = true,
    Locale locale = const Locale('fr'),
  }) => pumpApp(
    tester,
    locale: locale,
    smsPermissions: permissions,
    nativeSms: channel,
    smsAvailable: smsAvailable,
    seed: (db) async {
      if (enabled) {
        await db.writeMeta(SettingsRepository.mobileMoneySmsEnabledKey, 'true');
      }
    },
  );

  Future<void> openInbox(WidgetTester tester) async {
    await tapTab(tester, Icons.receipt_long_outlined);
    await tester.tap(find.byKey(const Key('smsInboxButton')));
    await tester.pumpAndSettle();
  }

  Future<void> openImportFromInbox(WidgetTester tester) async {
    await openInbox(tester);
    await tester.tap(find.byKey(const Key('smsHistoryImportButton')));
    await tester.pumpAndSettle();
  }

  /// [settle] faux quand une animation sans fin tourne (progression).
  Future<void> tapInScreen(
    WidgetTester tester,
    Finder finder, {
    bool settle = true,
  }) async {
    await tester.scrollUntilVisible(
      finder,
      100,
      scrollable: find.descendant(
        of: find.byType(SmsHistoryImportScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(finder);
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  /// Retour système (« Retour » Android).
  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  Future<int> rowCount(AppDatabase db) async =>
      (await db.select(db.smsImports).get()).length;

  final summary = find.byKey(const Key('smsHistorySummary'));

  String summaryText(WidgetTester tester) => tester.widget<Text>(summary).data!;

  group('accès', () {
    testWidgets('lecture activée : icône dans « À valider » et tuile des '
        'Réglages', (tester) async {
      await start(tester);

      await openInbox(tester);
      expect(find.byKey(const Key('smsHistoryImportButton')), findsOneWidget);

      await back(tester);
      await tapTab(tester, Icons.settings_outlined);
      expect(find.byKey(const Key('smsHistoryImportTile')), findsOneWidget);

      await tester.tap(find.byKey(const Key('smsHistoryImportTile')));
      await tester.pumpAndSettle();
      expect(find.byType(SmsHistoryImportScreen), findsOneWidget);
    });

    testWidgets('lecture désactivée : ni icône ni tuile', (tester) async {
      await start(tester, enabled: false);

      await openInbox(tester);
      expect(find.byKey(const Key('smsHistoryImportButton')), findsNothing);
      await back(tester);
      await tapTab(tester, Icons.settings_outlined);
      expect(find.byKey(const Key('smsHistoryImportTile')), findsNothing);
    });

    testWidgets('hors Android : ni icône ni tuile', (tester) async {
      await start(tester, smsAvailable: false);

      await openInbox(tester);
      expect(find.byKey(const Key('smsHistoryImportButton')), findsNothing);
      await back(tester);
      await tapTab(tester, Icons.settings_outlined);
      expect(find.byKey(const Key('smsHistoryImportTile')), findsNothing);
    });
  });

  group('import', () {
    testWidgets('30 jours par défaut : résultat chiffré puis « Voir »', (
      tester,
    ) async {
      inbox(recognised[0], daysAgo: 2);
      inbox(recognised[1], daysAgo: 20);
      inbox(recognised[0], daysAgo: 3); // même opération
      inbox(recognised[2], daysAgo: 45); // hors période
      final db = await start(tester);
      await openImportFromInbox(tester);

      expect(
        tester
            .widget<RadioGroup<Object>>(find.byType(RadioGroup<Object>))
            .groupValue,
        isNotNull,
      );
      await tapInScreen(tester, find.byKey(const Key('smsHistoryStart')));

      expect(
        summaryText(tester),
        '2 opérations ajoutées à valider · 1 déjà connue',
      );
      expect(await rowCount(db), 2);

      await tester.tap(find.byKey(const Key('smsHistoryView')));
      await tester.pumpAndSettle();
      expect(find.byType(SmsInboxScreen), findsOneWidget);
      expect(find.byType(SmsImportCard), findsNWidgets(2));
    });

    testWidgets('7 jours : SMS plus anciens ignorés', (tester) async {
      inbox(recognised[0], daysAgo: 2);
      inbox(recognised[1], daysAgo: 10);
      await start(tester);
      await openImportFromInbox(tester);

      await tapInScreen(tester, find.byKey(const Key('smsHistory_last7Days')));
      await tapInScreen(tester, find.byKey(const Key('smsHistoryStart')));

      expect(summaryText(tester), '1 opération ajoutée à valider');
    });

    testWidgets('3 mois', (tester) async {
      inbox(recognised[0], daysAgo: 80);
      await start(tester);
      await openImportFromInbox(tester);

      await tapInScreen(
        tester,
        find.byKey(const Key('smsHistory_last3Months')),
      );
      await tapInScreen(tester, find.byKey(const Key('smsHistoryStart')));

      expect(summaryText(tester), '1 opération ajoutée à valider');
    });

    testWidgets('dates choisies : sélecteur, plage affichée', (tester) async {
      await start(tester);
      await openImportFromInbox(tester);

      await tapInScreen(tester, find.byKey(const Key('smsHistory_custom')));
      expect(find.byType(DateRangePickerDialog), findsOneWidget);
      // Garde la plage proposée (30 derniers jours).
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Du 30 oct. 2026 au 28 nov. 2026'), findsOne);
    });

    testWidgets('rien sur la période', (tester) async {
      await start(tester);
      await openImportFromInbox(tester);

      await tapInScreen(tester, find.byKey(const Key('smsHistoryStart')));

      expect(summaryText(tester), 'Aucun SMS Mobile Money sur cette période.');
      expect(find.byKey(const Key('smsHistoryView')), findsNothing);
    });

    testWidgets('réimport : déjà connues, pas de « Voir »', (tester) async {
      inbox(recognised[0]);
      inbox(recognised[1]);
      await start(tester);
      await openImportFromInbox(tester);
      await tapInScreen(tester, find.byKey(const Key('smsHistoryStart')));
      await tester.tap(find.text('Fermer'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('smsHistoryImportButton')));
      await tester.pumpAndSettle();
      await tapInScreen(tester, find.byKey(const Key('smsHistoryStart')));

      expect(summaryText(tester), '2 déjà connues');
      expect(find.byKey(const Key('smsHistoryView')), findsNothing);
    });

    testWidgets('progression puis annulation', (tester) async {
      for (var i = 0; i < 3; i++) {
        inbox(recognised[i]);
      }
      final db = await start(tester);
      await openImportFromInbox(tester);
      channel.readGate = Completer<void>();

      await tapInScreen(
        tester,
        find.byKey(const Key('smsHistoryStart')),
        settle: false,
      );
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(
        find.text('Lecture des SMS… · aucune opération trouvée'),
        findsOneWidget,
      );

      await tester.tap(find.text('Annuler'));
      await tester.pump();
      channel.readGate!.complete();
      channel.readGate = null;
      await tester.pumpAndSettle();

      expect(find.textContaining('Import annulé'), findsOneWidget);
      expect(await rowCount(db), 0);
    });

    testWidgets('permission retirée : message, rien perdu', (tester) async {
      channel.readError = PlatformException(code: 'permission_denied');
      await start(tester);
      await openImportFromInbox(tester);

      await tapInScreen(tester, find.byKey(const Key('smsHistoryStart')));

      expect(find.textContaining("L'accès aux SMS n'est plus"), findsOne);
    });

    testWidgets('erreur de lecture : message', (tester) async {
      channel.readError = StateError('curseur fermé');
      await start(tester);
      await openImportFromInbox(tester);

      await tapInScreen(tester, find.byKey(const Key('smsHistoryStart')));

      expect(find.textContaining('Impossible de lire les SMS'), findsOne);
    });
  });

  group('proposition après activation', () {
    Future<void> activateFromSettings(WidgetTester tester) async {
      await tapTab(tester, Icons.settings_outlined);
      await tester.tap(find.byKey(const Key('mobileMoneySmsTile')));
      await tester.pumpAndSettle();
      final allow = find.text("Autoriser l'accès aux SMS");
      await tester.scrollUntilVisible(
        allow,
        100,
        scrollable: find.descendant(
          of: find.byType(MobileMoneySmsScreen),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(allow);
      await tester.pumpAndSettle();
    }

    testWidgets('« Plus tard » : rien importé', (tester) async {
      inbox(recognised[0]);
      permissions.current = SmsPermissionStatus.denied;
      final db = await start(tester, enabled: false);

      await activateFromSettings(tester);
      expect(find.text('Importer aussi les anciens SMS ?'), findsOneWidget);
      await tester.tap(find.text('Plus tard'));
      await tester.pumpAndSettle();

      expect(find.byType(SmsHistoryImportScreen), findsNothing);
      expect(channel.readCalls, 0);
      expect(await rowCount(db), 0);
    });

    testWidgets('« Importer » : 30 jours importés aussitôt', (tester) async {
      inbox(recognised[0], daysAgo: 5);
      inbox(recognised[1], daysAgo: 40);
      permissions.current = SmsPermissionStatus.denied;
      final db = await start(tester, enabled: false);

      await activateFromSettings(tester);
      await tester.tap(find.text('Importer'));
      await tester.pumpAndSettle();

      expect(find.byType(SmsHistoryImportScreen), findsOneWidget);
      expect(summaryText(tester), '1 opération ajoutée à valider');
      expect(await rowCount(db), 1);
    });
  });

  testWidgets('anglais', (tester) async {
    inbox(recognised[0]);
    await start(tester, locale: const Locale('en'));
    await openImportFromInbox(tester);

    expect(find.text('Last 30 days'), findsOneWidget);
    await tapInScreen(tester, find.byKey(const Key('smsHistoryStart')));
    expect(summaryText(tester), '1 transaction added for review');
  });

  for (final locale in const [Locale('fr'), Locale('en')]) {
    testWidgets('360 dp sans débordement (${locale.languageCode})', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(360, 640);
      addTearDown(tester.view.reset);
      for (var i = 0; i < 3; i++) {
        inbox(recognised[i]);
      }
      inbox(recognised[0]);
      channel.inbox.add(
        FakeInboxRow(99, 'OrangeMoney', 'Offre spéciale', testNow),
      );
      await start(tester, locale: locale);
      await openImportFromInbox(tester);
      expect(tester.takeException(), isNull);

      channel.readGate = Completer<void>();
      await tapInScreen(
        tester,
        find.byKey(const Key('smsHistoryStart')),
        settle: false,
      );
      expect(tester.takeException(), isNull);
      channel.readGate!.complete();
      channel.readGate = null;
      await tester.pumpAndSettle();

      expect(summary, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
