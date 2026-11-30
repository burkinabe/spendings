import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/category_repository.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';

/// Étape 4.1 : catégorie « Frais Mobile Money », transactions SMS.
void main() {
  late AppDatabase db;
  late TransactionRepository transactions;
  late CategoryRepository categories;
  var now = DateTime.utc(2026, 11, 30, 10);

  setUp(() {
    now = DateTime.utc(2026, 11, 30, 10);
    db = AppDatabase(NativeDatabase.memory());
    transactions = TransactionRepository(db, () => now);
    categories = CategoryRepository(db, () => now);
  });

  tearDown(() => db.close());

  final fees = defaultCategoryId(mobileMoneyFeesKey);
  final other = defaultCategoryId(otherExpenseKey);

  group('« Frais Mobile Money »', () {
    test('catégorie de dépense par défaut, en fin de liste', () async {
      final category = defaultCategories.last;
      expect(category.key, mobileMoneyFeesKey);
      expect(category.type, CategoryType.expense);
      expect(category.icon, 'wallet');
      expect(category.sortOrder, 15);
      // Aucune autre catégorie par défaut ne change d'ordre.
      expect([
        for (final c in defaultCategories) c.sortOrder,
      ], List.generate(16, (i) => i));

      final expenses = await categories.watchByType(CategoryType.expense).first;
      expect(expenses.last.id, fees);
    });

    test('ajoutée une seule fois, jamais recréée ni modifiée', () async {
      Future<List<CategoryRow>> rows() =>
          (db.select(db.categories)..where((t) => t.id.equals(fees))).get();

      await db.seedDefaultCategories();
      expect(await rows(), hasLength(1));

      await categories.update(
        id: fees,
        name: 'Frais Orange Money',
        icon: 'wallet',
        color: 0xFF000000,
      );
      await db.seedDefaultCategories();
      expect((await rows()).single.name, 'Frais Orange Money');

      await (db.update(db.categories)..where((t) => t.id.equals(fees))).write(
        CategoriesCompanion(deletedAt: Value(DateTime.utc(2026, 11, 30))),
      );
      await db.seedDefaultCategories();
      expect((await rows()).single.deletedAt, isNotNull);
    });

    test('repli des frais : Autres dépenses, puis première active', () async {
      expect((await categories.mobileMoneyFeesCategory())?.id, fees);

      await categories.archive(fees);
      expect((await categories.mobileMoneyFeesCategory())?.id, other);

      await categories.archive(other);
      expect(
        (await categories.mobileMoneyFeesCategory())?.id,
        defaultCategoryId('food'),
      );

      for (final category
          in await categories.watchByType(CategoryType.expense).first) {
        await categories.archive(category.id);
      }
      expect(await categories.mobileMoneyFeesCategory(), isNull);

      await categories.restore(fees);
      expect((await categories.mobileMoneyFeesCategory())?.id, fees);
    });
  });

  group('transactions SMS', () {
    Future<Transaction> add({
      TransactionSource source = TransactionSource.manual,
      String? externalRef,
    }) => transactions.addTransaction(
      type: TransactionType.expense,
      amount: Money(5000, Currency.xof),
      date: LocalDate(2026, 11, 30),
      categoryId: fees,
      source: source,
      externalRef: externalRef,
    );

    test('par défaut : manuelle, sans référence', () async {
      final created = await add();
      final stored = await transactions.findById(created.id);
      expect(stored?.source, TransactionSource.manual);
      expect(stored?.externalRef, isNull);
    });

    test('source sms et référence opérateur, espaces retirés', () async {
      final created = await add(
        source: TransactionSource.sms,
        externalRef: '  CI241130.1022.A12345 ',
      );
      final stored = await transactions.findById(created.id);
      expect(stored?.source, TransactionSource.sms);
      expect(stored?.externalRef, 'CI241130.1022.A12345');

      // Sans référence : accepté (certains SMS n'en ont pas).
      final noRef = await add(source: TransactionSource.sms);
      expect(
        (await transactions.findById(noRef.id))?.source,
        TransactionSource.sms,
      );
    });

    test('référence refusée sans sms, vide ou trop longue', () async {
      await expectLater(add(externalRef: 'REF1'), throwsArgumentError);
      await expectLater(
        add(source: TransactionSource.sms, externalRef: '   '),
        throwsArgumentError,
      );
      await expectLater(
        add(
          source: TransactionSource.sms,
          externalRef: 'R' * (maxExternalRefLength + 1),
        ),
        throwsArgumentError,
      );
      // 100 caractères : accepté.
      await add(
        source: TransactionSource.sms,
        externalRef: 'R' * maxExternalRefLength,
      );
      // Rien d'écrit pour les refus.
      expect(await db.select(db.transactions).get(), hasLength(1));
    });

    test('une modification garde source et référence', () async {
      final created = await add(
        source: TransactionSource.sms,
        externalRef: 'MP241130.0001',
      );
      now = now.add(const Duration(minutes: 1));
      expect(
        await transactions.updateTransaction(
          id: created.id,
          type: TransactionType.expense,
          amount: Money(5500, Currency.xof),
          date: LocalDate(2026, 11, 29),
          categoryId: other,
          note: 'Frais de retrait',
        ),
        isTrue,
      );

      final stored = await transactions.findById(created.id);
      expect(stored?.amount, Money(5500, Currency.xof));
      expect(stored?.note, 'Frais de retrait');
      expect(stored?.source, TransactionSource.sms);
      expect(stored?.externalRef, 'MP241130.0001');
    });

    test('défaut SQL de la source : « manual »', () async {
      await db.customStatement(
        'INSERT INTO transactions (id, updated_at, device_id, type, '
        'amount_minor, currency, date, category_id) VALUES '
        "('11111111-1111-4111-8111-111111111111', '2026-11-30T10:00:00.000Z', "
        "'d', 'expense', 1, "
        "'XOF', '2026-11-30', '$fees')",
      );
      final row = await db.select(db.transactions).getSingle();
      expect(row.source, TransactionSource.manual);
      expect(TransactionSource.manual.name, 'manual');
    });
  });
}
