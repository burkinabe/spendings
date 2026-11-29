import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/people/data/person_repository.dart';

void main() {
  late AppDatabase db;
  late DebtRepository debts;
  late PersonRepository people;
  late DateTime now;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime.utc(2026, 11, 29, 10);
    debts = DebtRepository(db, () => now);
    people = PersonRepository(db, () => now);
  });

  tearDown(() => db.close());

  final nov20 = LocalDate(2026, 11, 20);

  test('le sens est stocké en i_owe / owed_to_me', () async {
    final ali = await people.add(name: 'Ali');
    await debts.add(
      direction: DebtDirection.owedToMe,
      personId: ali.id,
      amount: Money(15000, Currency.xof),
      date: nov20,
    );
    await debts.add(
      direction: DebtDirection.iOwe,
      personId: ali.id,
      amount: Money(2000, Currency.eur),
      date: nov20,
    );

    final stored = await db
        .customSelect('SELECT direction FROM debts ORDER BY direction')
        .map((row) => row.read<String>('direction'))
        .get();
    expect(stored, ['i_owe', 'owed_to_me']);
  });

  test('ajouter : champs, devise, note nettoyée', () async {
    final ali = await people.add(name: 'Ali');
    final created = await debts.add(
      direction: DebtDirection.iOwe,
      personId: ali.id,
      amount: Money(2050, Currency.eur),
      date: nov20,
      dueDate: LocalDate(2026, 12, 20),
      note: '  Loyer ',
    );

    final row = await (db.select(
      db.debts,
    )..where((t) => t.id.equals(created.id))).getSingle();
    expect(row.direction, DebtDirection.iOwe);
    expect(row.personId, ali.id);
    expect(row.amountMinor, 2050);
    expect(row.currency, 'EUR');
    expect(row.date, nov20);
    expect(row.dueDate, LocalDate(2026, 12, 20));
    expect(row.note, 'Loyer');
    expect(row.updatedAt, now);
    expect(row.deletedAt, isNull);
  });

  test('échéance avant la date ou montant nul refusés', () async {
    expect(
      () => debts.add(
        direction: DebtDirection.iOwe,
        personId: 'x' * 36,
        amount: Money(100, Currency.xof),
        date: nov20,
        dueDate: LocalDate(2026, 11, 19),
      ),
      throwsArgumentError,
    );
    expect(
      () => debts.add(
        direction: DebtDirection.iOwe,
        personId: 'x' * 36,
        amount: Money(0, Currency.xof),
        date: nov20,
      ),
      throwsArgumentError,
    );
    // Échéance le jour même : permise.
    await debts.add(
      direction: DebtDirection.iOwe,
      personId: 'x' * 36,
      amount: Money(100, Currency.xof),
      date: nov20,
      dueDate: nov20,
    );
    expect(await db.select(db.debts).get(), hasLength(1));
  });

  test('liste : la plus récente d\'abord, avec sa personne', () async {
    final ali = await people.add(name: 'Ali');
    final awa = await people.add(name: 'Awa');
    final old = await debts.add(
      direction: DebtDirection.iOwe,
      personId: ali.id,
      amount: Money(100, Currency.xof),
      date: LocalDate(2026, 11, 1),
    );
    final recent = await debts.add(
      direction: DebtDirection.owedToMe,
      personId: awa.id,
      amount: Money(200, Currency.xof),
      date: nov20,
    );
    now = now.add(const Duration(minutes: 1));
    final sameDayLater = await debts.add(
      direction: DebtDirection.owedToMe,
      personId: ali.id,
      amount: Money(300, Currency.xof),
      date: nov20,
    );

    final list = await debts.watchAll().first;
    expect(list.map((e) => e.debt.id), [sameDayLater.id, recent.id, old.id]);
    expect(list[1].person!.name, 'Awa');
    expect(list[1].debt.signedAmount, Money(200, Currency.xof));
    expect(list[2].debt.signedAmount, Money(-100, Currency.xof));
  });

  test('personne supprimée ou absente : inconnue', () async {
    final ali = await people.add(name: 'Ali');
    await debts.add(
      direction: DebtDirection.iOwe,
      personId: ali.id,
      amount: Money(100, Currency.xof),
      date: nov20,
    );
    await people.delete(ali.id);

    final list = await debts.watchAll().first;
    expect(list.single.person, isNull);
  });

  test('hasDebts', () async {
    final ali = await people.add(name: 'Ali');
    final awa = await people.add(name: 'Awa');
    await debts.add(
      direction: DebtDirection.iOwe,
      personId: ali.id,
      amount: Money(100, Currency.xof),
      date: nov20,
    );

    expect(await debts.hasDebts(ali.id), isTrue);
    expect(await debts.hasDebts(awa.id), isFalse);
  });
}
