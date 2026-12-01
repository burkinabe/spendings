import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/mobile_money/data/sms_history_importer.dart';
import 'package:spendings/features/mobile_money/data/sms_import_repository.dart';
import 'package:spendings/features/mobile_money/domain/mobile_money_sms_state.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';
import 'package:spendings/features/mobile_money/domain/sms_import_period.dart';

import '../../../helpers.dart';
import '../fake_native_sms_channel.dart';
import '../fixture_cases.dart';

void main() {
  final orange = FixtureFile.load(
    orangeFixturesPath,
    MobileMoneyOperator.orangeMoney,
  );
  final moov = FixtureFile.load(
    moovFixturesPath,
    MobileMoneyOperator.moovMoney,
  );
  final recognised = [
    ...orange.cases.where((c) => c.expectedJson != null),
    ...moov.cases.where((c) => c.expectedJson != null),
  ];

  // Période large : toutes les fixtures (2020–2026) y tombent.
  final now = DateTime(2026, 12, 1, 12);
  final period = SmsImportPeriod.raw(DateTime(2020), DateTime(2027));

  late AppDatabase db;
  late FakeNativeSmsChannel channel;
  late SmsImportRepository repository;
  late SmsHistoryImporter importer;
  var nextId = 1;

  setUp(() {
    db = memoryDatabase();
    channel = FakeNativeSmsChannel();
    repository = SmsImportRepository(db, () => testNow);
    importer = SmsHistoryImporter(channel, repository);
    nextId = 1;
  });

  tearDown(() => db.close());

  void inboxAdd(String address, String body, DateTime date) =>
      channel.inbox.add(FakeInboxRow(nextId++, address, body, date));

  void inboxFixture(FixtureCase c) => inboxAdd(c.sender, c.body, c.receivedAt);

  Future<SmsHistoryImportResult> run({
    SmsImportPeriod? within,
    MobileMoneySmsState state = MobileMoneySmsState.enabled,
    SmsHistoryImportCancel? cancel,
    void Function(SmsHistoryImportProgress)? onProgress,
  }) => importer.run(
    within ?? period,
    state: state,
    cancel: cancel,
    onProgress: onProgress,
  );

  Future<int> rowCount() async => (await db.select(db.smsImports).get()).length;

  test('compte ajoutées, déjà connues, non reconnues ; autres SMS '
      'parcourus sans import', () async {
    for (final c in recognised.take(3)) {
      inboxFixture(c);
    }
    inboxFixture(recognised.first); // même opération reçue deux fois
    inboxAdd('OrangeMoney', 'Profitez de notre offre !', DateTime(2026, 11, 2));
    inboxAdd('Maman', 'Tu rentres quand ?', DateTime(2026, 11, 3));
    inboxAdd('+22670000000', 'Salut', DateTime(2026, 11, 4));

    final result = await run();

    expect(result.cancelled, isFalse);
    expect(
      result.counts,
      const SmsHistoryImportProgress(
        scanned: 7,
        imported: 3,
        duplicates: 1,
        unrecognised: 1,
      ),
    );
    expect(result.counts.found, 5);
    expect(await rowCount(), 3);
  });

  test('opérations déjà validées ou ignorées : déjà connues', () async {
    final accepted = recognised[0];
    final ignored = recognised[1];
    for (final c in [accepted, ignored]) {
      await repository.importSms(
        sender: c.sender,
        body: c.body,
        receivedAt: c.receivedAt,
      );
    }
    final rows = await db.select(db.smsImports).get();
    await repository.accept(rows[0].id);
    await repository.markIgnored(rows[1].id);
    inboxFixture(accepted);
    inboxFixture(ignored);

    final result = await run();

    expect(result.counts.imported, 0);
    expect(result.counts.duplicates, 2);
    expect(await rowCount(), 2);
  });

  test('réimport de la même période : aucune ajoutée', () async {
    for (final c in recognised.take(4)) {
      inboxFixture(c);
    }

    final first = await run();
    final second = await run();

    expect(first.counts.imported, 4);
    expect(second.counts.imported, 0);
    expect(second.counts.duplicates, 4);
    expect(await rowCount(), 4);
  });

  test('plusieurs pages, même date : rien sauté ni répété', () async {
    final sameInstant = DateTime(2026, 11, 20, 10);
    for (var i = 0; i < 450; i++) {
      // Textes distincts reconnus : montants différents.
      final c = recognised[i % recognised.length];
      inboxAdd(c.sender, c.body, i < 300 ? sameInstant : c.receivedAt);
    }
    for (var i = 0; i < 120; i++) {
      inboxAdd('Maman', 'message $i', sameInstant);
    }

    final result = await run();

    expect(channel.readCalls, 3, reason: '200 + 200 + 50');
    expect(result.counts.scanned, 570);
    expect(result.counts.found, 450);
  });

  test('période respectée : SMS hors période ignorés', () async {
    inboxAdd(recognised[0].sender, recognised[0].body, DateTime(2026, 10, 31));
    inboxAdd(recognised[1].sender, recognised[1].body, DateTime(2026, 11, 15));
    inboxAdd(recognised[2].sender, recognised[2].body, DateTime(2026, 12, 2));

    final result = await run(
      within: SmsImportPeriod.custom(
        DateTime(2026, 11, 1),
        DateTime(2026, 11, 30),
        now,
      ),
    );

    expect(result.counts.found, 1);
  });

  test('progression après chaque SMS', () async {
    for (final c in recognised.take(3)) {
      inboxFixture(c);
    }
    final seen = <int>[];

    await run(onProgress: (p) => seen.add(p.found));

    expect(seen.take(3), [1, 2, 3]);
    expect(seen.last, 3);
  });

  test('annulation : arrêt entre deux SMS, ce qui est importé reste', () async {
    for (final c in recognised.take(5)) {
      inboxFixture(c);
    }
    final cancel = SmsHistoryImportCancel();

    final result = await run(
      cancel: cancel,
      onProgress: (p) {
        if (p.imported == 2) cancel.cancel();
      },
    );

    expect(result.cancelled, isTrue);
    expect(result.counts.imported, 2);
    expect(await rowCount(), 2);
  });

  test('permission refusée : exception marquée, rien importé', () async {
    inboxFixture(recognised.first);
    channel.readError = PlatformException(code: 'permission_denied');

    await expectLater(
      run(),
      throwsA(
        isA<SmsHistoryReadException>().having(
          (e) => e.permissionDenied,
          'permissionDenied',
          isTrue,
        ),
      ),
    );
    expect(await rowCount(), 0);
    expect(importer.running, isFalse);
  });

  test('erreur de lecture en cours de route : ce qui précède reste', () async {
    for (var i = 0; i < 250; i++) {
      final c = recognised[i % recognised.length];
      inboxAdd(c.sender, c.body, c.receivedAt);
    }
    final before = await rowCount();
    channel
      ..readError = StateError('curseur fermé')
      ..readErrorAtCall = 2;

    final error = await run().then<Object?>(
      (_) => null,
      onError: (Object e) => e,
    );

    expect(error, isA<SmsHistoryReadException>());
    final partial = (error! as SmsHistoryReadException).partial;
    expect(partial.found, 200);
    expect(await rowCount(), before + partial.imported);
    expect(error.toString(), isNot(contains(recognised.first.body)));
  });

  test('refusé si la lecture n\'est pas activée', () async {
    for (final state in [
      MobileMoneySmsState.disabled,
      MobileMoneySmsState.permissionRevoked,
      MobileMoneySmsState.unavailable,
    ]) {
      await expectLater(run(state: state), throwsStateError);
    }
    expect(channel.readCalls, 0);
  });

  test('un seul import à la fois', () async {
    for (final c in recognised.take(3)) {
      inboxFixture(c);
    }

    final first = run();
    await expectLater(run(), throwsStateError);
    await first;

    expect(importer.running, isFalse);
    await expectLater(run(), completes);
  });

  test('période vide : rien trouvé', () async {
    final result = await run();

    expect(result.counts, const SmsHistoryImportProgress());
    expect(channel.readCalls, 1);
  });
}
