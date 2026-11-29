import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/clock.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/database/database_providers.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/data/repayment_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/people/data/person_repository.dart';

Money xof(int minor) => Money(minor, Currency.xof);

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  var now = DateTime.utc(2026, 11, 29, 10);

  setUp(() {
    now = DateTime.utc(2026, 11, 29, 10);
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

  Future<String> person(String name) async =>
      (await container.read(personRepositoryProvider).add(name: name)).id;

  Future<Debt> add(
    String personId,
    DebtDirection direction,
    int minor, {
    Currency currency = Currency.xof,
  }) {
    now = now.add(const Duration(seconds: 1));
    return container
        .read(debtRepositoryProvider)
        .add(
          direction: direction,
          personId: personId,
          amount: Money(minor, currency),
          date: LocalDate(2026, 11, 20),
        );
  }

  /// Valeur courante d'un provider dérivé, après la mise à jour du flux.
  Future<T> current<T>(ProviderListenable<AsyncValue<T>> provider) async {
    // Un provider sans abonné est mis en pause : on l'écoute.
    container.listen(provider, (_, _) {});
    await container.read(debtsProvider.future);
    await pumpEventQueue();
    return container.read(provider).requireValue;
  }

  test('soldes de toutes les personnes, isolés', () async {
    final ali = await person('Ali');
    final awa = await person('Awa');
    await add(ali, DebtDirection.owedToMe, 15000);
    await add(ali, DebtDirection.iOwe, 5000);
    await add(awa, DebtDirection.iOwe, 2000);
    await add(awa, DebtDirection.owedToMe, 300, currency: Currency.eur);

    final balances = await current(personBalancesProvider);

    expect(balances[ali], [xof(10000)]);
    // Ordre de première apparition dans les listes : la plus récente
    // d'abord, donc l'euro (ajouté après) en premier.
    expect(balances[awa], [Money(300, Currency.eur), xof(-2000)]);
  });

  test('dettes d\'une personne, dans l\'ordre des listes', () async {
    final ali = await person('Ali');
    final awa = await person('Awa');
    final first = await add(ali, DebtDirection.iOwe, 1000);
    await add(awa, DebtDirection.iOwe, 2000);
    final second = await add(ali, DebtDirection.owedToMe, 3000);

    final debts = await current(debtsForPersonProvider(ali));

    expect(debts.map((e) => e.debt.id), [second.id, first.id]);
  });

  test(
    'solde mis à jour en direct : ajout, remboursement, suppression',
    () async {
      final ali = await person('Ali');
      expect(await current(personBalanceProvider(ali)), isEmpty);

      final loan = await add(ali, DebtDirection.owedToMe, 15000);
      expect(await current(personBalanceProvider(ali)), [xof(15000)]);

      final repayments = container.read(repaymentRepositoryProvider);
      final repayment = await repayments.add(
        debtId: loan.id,
        amount: xof(5000),
        date: LocalDate(2026, 11, 25),
      );
      expect(await current(personBalanceProvider(ali)), [xof(10000)]);

      // Un remboursement supprimé ne compte plus.
      await repayments.delete(repayment.id);
      expect(await current(personBalanceProvider(ali)), [xof(15000)]);

      final debt = await add(ali, DebtDirection.iOwe, 4000);
      expect(await current(personBalanceProvider(ali)), [xof(11000)]);

      // Une dette supprimée ne compte plus.
      await container.read(debtRepositoryProvider).delete(debt.id);
      expect(await current(personBalanceProvider(ali)), [xof(15000)]);

      // Entièrement remboursée : quitte.
      await repayments.add(
        debtId: loan.id,
        amount: xof(15000),
        date: LocalDate(2026, 11, 26),
      );
      expect(await current(personBalanceProvider(ali)), isEmpty);
    },
  );

  test('personne en direct ; null une fois supprimée', () async {
    final ali = await person('Ali');
    final provider = personByIdProvider(ali);
    container.listen(provider, (_, _) {});

    expect((await container.read(provider.future))?.name, 'Ali');

    now = now.add(const Duration(seconds: 1));
    await container.read(personRepositoryProvider).delete(ali);
    await pumpEventQueue();

    expect(container.read(provider).requireValue, isNull);
    final unknown = personByIdProvider('inconnue');
    container.listen(unknown, (_, _) {});
    expect(await container.read(unknown.future), isNull);
  });
}
