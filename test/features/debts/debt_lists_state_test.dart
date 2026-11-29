import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/clock.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/database/database_providers.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';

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
}
