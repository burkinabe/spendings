import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/clock.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/database/database_providers.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/data/repayment_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/debts/domain/debt_arrangement.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  final now = DateTime.utc(2026, 11, 29, 10);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => now),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<Debt> add(DebtDirection direction, int day) => container
      .read(debtRepositoryProvider)
      .add(
        direction: direction,
        personId: 'p' * 36,
        amount: Money(day * 100, Currency.xof),
        date: LocalDate(2026, 11, day),
      );

  Future<List<String>> idsOf(DebtDirection direction) async {
    // Un provider sans abonné est mis en pause : on l'écoute.
    container.listen(debtsByDirectionProvider(direction), (_, _) {});
    await container.read(debtsProvider.future);
    await pumpEventQueue();
    return container
        .read(debtsByDirectionProvider(direction))
        .requireValue
        .map((e) => e.debt.id)
        .toList();
  }

  test('séparation par sens, la plus récente d\'abord', () async {
    final oldDebt = await add(DebtDirection.iOwe, 1);
    final loan = await add(DebtDirection.owedToMe, 10);
    final recentDebt = await add(DebtDirection.iOwe, 20);

    expect(await idsOf(DebtDirection.iOwe), [recentDebt.id, oldDebt.id]);
    expect(await idsOf(DebtDirection.owedToMe), [loan.id]);
  });

  test('sous-onglet : « Je dois » au départ, gardé une fois choisi', () {
    expect(container.read(debtTabProvider), DebtDirection.iOwe);

    container.read(debtTabProvider.notifier).select(DebtDirection.owedToMe);

    expect(container.read(debtTabProvider), DebtDirection.owedToMe);
  });
  test('soldées masquées et tri, mis à jour en direct (phase 2.8)', () async {
    Future<Debt> debt(int day, {LocalDate? due}) => container
        .read(debtRepositoryProvider)
        .add(
          direction: DebtDirection.iOwe,
          personId: 'p' * 36,
          amount: Money(1000, Currency.xof),
          date: LocalDate(2026, 11, day),
          dueDate: due,
        );
    final noDue = await debt(20);
    final overdue = await debt(1, due: LocalDate(2026, 11, 10));
    final upcoming = await debt(5, due: LocalDate(2026, 12, 15));
    final settled = await debt(3);
    final repayments = container.read(repaymentRepositoryProvider);
    await repayments.add(
      debtId: settled.id,
      amount: Money(1000, Currency.xof),
      date: LocalDate(2026, 11, 4),
    );
    final settings = container.read(settingsRepositoryProvider);

    // Défauts : soldées masquées, « Plus récentes ».
    expect(await idsOf(DebtDirection.iOwe), [
      noDue.id,
      upcoming.id,
      overdue.id,
    ]);

    await settings.setDebtsShowSettled(true);
    expect(await idsOf(DebtDirection.iOwe), [
      noDue.id,
      upcoming.id,
      settled.id,
      overdue.id,
    ]);

    await settings.setDebtsSort(DebtSort.dueDate);
    expect(await idsOf(DebtDirection.iOwe), [
      overdue.id,
      upcoming.id,
      noDue.id,
      settled.id,
    ]);

    // Remboursée entièrement : passe dans les soldées, puis disparaît.
    await repayments.add(
      debtId: overdue.id,
      amount: Money(1000, Currency.xof),
      date: LocalDate(2026, 11, 29),
    );
    expect(await idsOf(DebtDirection.iOwe), [
      upcoming.id,
      noDue.id,
      settled.id,
      overdue.id,
    ]);
    await settings.setDebtsShowSettled(false);
    expect(await idsOf(DebtDirection.iOwe), [upcoming.id, noDue.id]);

    // Toutes les dettes du sens, soldées comprises, restent disponibles.
    container.listen(
      allDebtsByDirectionProvider(DebtDirection.iOwe),
      (_, _) {},
    );
    await pumpEventQueue();
    expect(
      container
          .read(allDebtsByDirectionProvider(DebtDirection.iOwe))
          .requireValue,
      hasLength(4),
    );
  });
}
