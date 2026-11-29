import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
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
}
