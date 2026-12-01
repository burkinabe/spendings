import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/mobile_money/data/mobile_money_sms_sync.dart';
import 'package:spendings/features/mobile_money/data/sms_import_repository.dart';
import 'package:spendings/features/mobile_money/domain/mobile_money_sms_state.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';
import 'package:spendings/features/mobile_money/domain/sms_import.dart';

import '../../../helpers.dart';
import '../fake_native_sms_channel.dart';
import '../fixture_cases.dart';

/// Dépôt dont l'import échoue pour un texte donné.
class _FailingRepository extends SmsImportRepository {
  _FailingRepository(super.db, super.now, this.failingBody);

  final String failingBody;

  @override
  Future<SmsImportResult> importSms({
    required String sender,
    required String body,
    required DateTime receivedAt,
  }) {
    if (body == failingBody) throw StateError('base indisponible');
    return super.importSms(sender: sender, body: body, receivedAt: receivedAt);
  }
}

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
    ...orange.cases.where((c) => c.expectedJson != null).take(2),
    moov.cases.firstWhere((c) => c.expectedJson != null),
  ];

  late AppDatabase db;
  late FakeNativeSmsChannel channel;
  late MobileMoneySmsSync sync;
  final reported = <FlutterErrorDetails>[];

  setUp(() {
    db = memoryDatabase();
    channel = FakeNativeSmsChannel();
    sync = MobileMoneySmsSync(channel, SmsImportRepository(db, () => testNow));
    reported.clear();
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = previous);
  });

  tearDown(() => db.close());

  Future<List<SmsImportRow>> rows() => db.select(db.smsImports).get();

  void receive(FixtureCase c) =>
      channel.receive(c.sender, c.body, c.receivedAt);

  group('activée', () {
    test('récepteur activé, file importée puis acquittée', () async {
      recognised.forEach(receive);

      await sync.applyState(MobileMoneySmsState.enabled);

      expect(channel.receiverEnabled, isTrue);
      expect(await rows(), hasLength(recognised.length));
      expect(
        (await rows()).every((r) => r.status == SmsImportStatus.pending),
        isTrue,
      );
      expect(channel.queue, isEmpty);
      expect(channel.acknowledged, hasLength(recognised.length));
    });

    test('date de réception conservée', () async {
      receive(recognised.first);

      await sync.applyState(MobileMoneySmsState.enabled);

      final row = (await rows()).single;
      expect(row.receivedAt.toUtc(), recognised.first.receivedAt.toUtc());
    });

    test('doublon et SMS non reconnu : acquittés sans proposition', () async {
      final c = recognised.first;
      receive(c);
      receive(c);
      channel.receive('OrangeMoney', 'Bonjour, offre spéciale !', testNow);

      await sync.applyState(MobileMoneySmsState.enabled);

      expect(await rows(), hasLength(1));
      expect(channel.queue, isEmpty);
      expect(channel.acknowledged, hasLength(3));
    });

    test('import en échec : SMS gardé en file, les autres traités', () async {
      final failing = recognised.first;
      sync = MobileMoneySmsSync(
        channel,
        _FailingRepository(db, () => testNow, failing.body),
      );
      receive(failing);
      receive(recognised[1]);

      await sync.applyState(MobileMoneySmsState.enabled);

      expect(await rows(), hasLength(1));
      expect(channel.queue.map((s) => s.body), [failing.body]);
      expect(reported, hasLength(1));
      // Jamais de texte de SMS dans l'erreur signalée.
      expect(reported.single.toString(), isNot(contains(failing.body)));
    });

    test('file illisible : erreur signalée, rien ne plante', () async {
      channel.pendingError = StateError('canal indisponible');

      await sync.applyState(MobileMoneySmsState.enabled);

      expect(reported, hasLength(1));
      expect(await rows(), isEmpty);
    });

    test('drain : nouveaux SMS traités', () async {
      await sync.applyState(MobileMoneySmsState.enabled);
      receive(recognised.first);

      await sync.drain();

      expect(await rows(), hasLength(1));
      expect(channel.queue, isEmpty);
    });

    test('deux déclencheurs rapprochés : un seul traitement en plus', () async {
      await sync.applyState(MobileMoneySmsState.enabled);
      expect(channel.pendingCalls, 1);

      channel.gate = Completer<void>();
      receive(recognised.first);
      final first = sync.drain();
      final second = sync.drain();
      final third = sync.drain();
      channel.gate!.complete();
      channel.gate = null;
      await Future.wait([first, second, third]);

      // 1 (activation) + 1 (en cours) + 1 (relance pour les appels suivants).
      expect(channel.pendingCalls, 3);
      expect(await rows(), hasLength(1));
    });
  });

  group('désactivée', () {
    test('récepteur désactivé, file vidée, rien importé', () async {
      receive(recognised.first);

      await sync.applyState(MobileMoneySmsState.disabled);

      expect(channel.receiverEnabled, isFalse);
      expect(channel.clearCalls, 1);
      expect(channel.queue, isEmpty);
      expect(channel.pendingCalls, 0);
      expect(await rows(), isEmpty);
    });

    test('drain sans effet', () async {
      await sync.applyState(MobileMoneySmsState.disabled);
      receive(recognised.first);

      await sync.drain();

      expect(channel.pendingCalls, 0);
      expect(await rows(), isEmpty);
    });

    test('activée puis désactivée : propositions conservées', () async {
      receive(recognised.first);
      await sync.applyState(MobileMoneySmsState.enabled);
      receive(recognised[1]);

      await sync.applyState(MobileMoneySmsState.disabled);

      expect(channel.enabledHistory, [true, false]);
      expect(channel.queue, isEmpty);
      expect(await rows(), hasLength(1));
    });

    test('permission retirée : comme désactivée', () async {
      await sync.applyState(MobileMoneySmsState.enabled);
      receive(recognised.first);

      await sync.applyState(MobileMoneySmsState.permissionRevoked);

      expect(channel.receiverEnabled, isFalse);
      expect(channel.queue, isEmpty);
      expect(await rows(), isEmpty);
    });

    test('désactivée pendant un traitement : file vidée ensuite', () async {
      await sync.applyState(MobileMoneySmsState.enabled);
      channel.gate = Completer<void>();
      receive(recognised.first);
      receive(recognised[1]);
      final running = sync.drain();

      final disabling = sync.applyState(MobileMoneySmsState.disabled);
      channel.gate!.complete();
      channel.gate = null;
      await Future.wait([running, disabling]);

      expect(channel.receiverEnabled, isFalse);
      expect(channel.queue, isEmpty);
      // Arrêté avant le premier SMS : rien importé après le retrait.
      expect(await rows(), isEmpty);
    });
  });

  test('indisponible (hors Android) : aucun appel au canal', () async {
    await sync.applyState(MobileMoneySmsState.unavailable);
    await sync.drain();

    expect(channel.enabledHistory, isEmpty);
    expect(channel.pendingCalls, 0);
    expect(channel.clearCalls, 0);
  });
}
