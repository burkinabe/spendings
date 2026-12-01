import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/debts/domain/debt_arrangement.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = SettingsRepository(db);
  });

  tearDown(() => db.close());

  test('sans réglage : XOF', () async {
    expect(await repository.watchDefaultCurrency().first, Currency.xof);
  });

  test('écrire puis relire', () async {
    await repository.setDefaultCurrency(Currency.eur);

    expect(await repository.watchDefaultCurrency().first, Currency.eur);
    expect(await db.readMeta('default_currency'), 'EUR');
  });

  test('code inconnu : XOF', () async {
    await db.writeMeta('default_currency', 'ZZZ');

    expect(await repository.watchDefaultCurrency().first, Currency.xof);
  });

  test('le flux suit les changements', () async {
    final emissions = <Currency>[];
    final subscription = repository.watchDefaultCurrency().listen(
      emissions.add,
    );
    addTearDown(subscription.cancel);

    await pumpEventQueue();
    await repository.setDefaultCurrency(Currency.usd);
    await pumpEventQueue();
    await repository.setDefaultCurrency(Currency.xof);
    await pumpEventQueue();

    expect(emissions, [Currency.xof, Currency.usd, Currency.xof]);
  });
  group('lecture des SMS Mobile Money (phase 4.6)', () {
    test('sans réglage : désactivée', () async {
      expect(await repository.watchMobileMoneySmsEnabled().first, isFalse);
    });

    test('écrire puis relire', () async {
      await repository.setMobileMoneySmsEnabled(true);

      expect(await repository.watchMobileMoneySmsEnabled().first, isTrue);
      expect(await db.readMeta('mobile_money_sms_enabled'), 'true');

      await repository.setMobileMoneySmsEnabled(false);

      expect(await repository.watchMobileMoneySmsEnabled().first, isFalse);
    });

    test('valeur illisible : désactivée', () async {
      await db.writeMeta('mobile_money_sms_enabled', 'oui');

      expect(await repository.watchMobileMoneySmsEnabled().first, isFalse);
    });
  });

  group('filtres des dettes (phase 2.8)', () {
    test('sans réglage : soldées masquées, « Plus récentes »', () async {
      expect(await repository.watchDebtsShowSettled().first, isFalse);
      expect(await repository.watchDebtsSort().first, DebtSort.recent);
    });

    test('écrire puis relire', () async {
      await repository.setDebtsShowSettled(true);
      await repository.setDebtsSort(DebtSort.dueDate);

      expect(await repository.watchDebtsShowSettled().first, isTrue);
      expect(await repository.watchDebtsSort().first, DebtSort.dueDate);
      expect(await db.readMeta('debts_show_settled'), 'true');
      expect(await db.readMeta('debts_sort'), 'due_date');

      await repository.setDebtsShowSettled(false);
      expect(await repository.watchDebtsShowSettled().first, isFalse);
    });

    test('valeurs inconnues : défauts', () async {
      await db.writeMeta('debts_show_settled', 'oui');
      await db.writeMeta('debts_sort', 'amount');

      expect(await repository.watchDebtsShowSettled().first, isFalse);
      expect(await repository.watchDebtsSort().first, DebtSort.recent);
    });
  });
}
