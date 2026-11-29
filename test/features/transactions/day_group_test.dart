import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/features/transactions/domain/day_group.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/presentation/day_label.dart';
import 'package:spendings/l10n/app_localizations.dart';

var _next = 0;

TransactionWithCategory _item(
  LocalDate date,
  int amount, {
  TransactionType type = TransactionType.expense,
  Currency currency = Currency.xof,
}) => (
  transaction: Transaction(
    id: 'id-${_next++}',
    type: type,
    amount: Money(amount, currency),
    date: date,
    categoryId: 'cat',
  ),
  category: null,
);

void main() {
  final d28 = LocalDate(2026, 11, 28);
  final d27 = LocalDate(2026, 11, 27);
  final d20 = LocalDate(2026, 11, 20);

  group('groupByDay', () {
    test('liste vide', () {
      expect(groupByDay([], {}), isEmpty);
    });

    test('groupes dans l\'ordre, ordre interne conservé', () {
      final items = [
        _item(d28, 100),
        _item(d28, 200),
        _item(d27, 300),
        _item(d20, 400),
      ];
      final groups = groupByDay(items, {});

      expect(groups.map((g) => g.date), [d28, d27, d20]);
      expect(groups.first.items, [items[0], items[1]]);
      expect(groups.first.totals, [Money(-300, Currency.xof)]);
    });

    test('un jour coupé par la pagination garde le total complet', () {
      final items = [_item(d28, 100), _item(d27, 300)];
      final groups = groupByDay(items, {
        d27: [Money(-1300, Currency.xof)],
      });

      expect(groups.last.items, hasLength(1));
      expect(groups.last.totals, [Money(-1300, Currency.xof)]);
    });
  });

  group('netTotals', () {
    test('revenus positifs, dépenses négatives, un total par devise', () {
      final totals = netTotals([
        _item(d28, 500).transaction,
        _item(d28, 2000, type: TransactionType.income).transaction,
        _item(d28, 150, currency: Currency.eur).transaction,
      ]);
      expect(totals, [Money(-150, Currency.eur), Money(1500, Currency.xof)]);
    });
  });

  group('dayLabel', () {
    setUpAll(initializeDateFormatting);

    String label(LocalDate date, LocalDate today, String locale) => dayLabel(
      date,
      today: today,
      l10n: lookupAppLocalizations(Locale(locale)),
      locale: locale,
    );

    test('aujourd\'hui, hier, jour de l\'année, autre année (fr)', () {
      expect(label(d28, d28, 'fr'), 'Aujourd\'hui');
      expect(label(d27, d28, 'fr'), 'Hier');
      expect(label(LocalDate(2026, 11, 21), d28, 'fr'), 'samedi 21 novembre');
      expect(label(LocalDate(2024, 12, 3), d28, 'fr'), 'mardi 3 décembre 2024');
    });

    test('hier au changement d\'année', () {
      final newYear = LocalDate(2027, 1, 1);
      expect(label(LocalDate(2026, 12, 31), newYear, 'fr'), 'Hier');
      expect(
        label(LocalDate(2026, 12, 30), newYear, 'fr'),
        'mercredi 30 décembre 2026',
      );
    });

    test('en anglais', () {
      expect(label(d28, d28, 'en'), 'Today');
      expect(label(d27, d28, 'en'), 'Yesterday');
      expect(
        label(LocalDate(2026, 11, 21), d28, 'en'),
        'Saturday, November 21',
      );
      expect(
        label(LocalDate(2024, 12, 3), d28, 'en'),
        'Tuesday, December 3, 2024',
      );
    });
  });
}
