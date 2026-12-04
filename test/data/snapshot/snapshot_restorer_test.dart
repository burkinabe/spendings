import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/snapshot/snapshot.dart';
import 'package:spendings/data/snapshot/snapshot_exception.dart';
import 'package:spendings/data/snapshot/snapshot_exporter.dart';
import 'package:spendings/data/snapshot/snapshot_restorer.dart';
import 'package:spendings/data/snapshot/snapshot_validation.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';
import 'package:spendings/features/mobile_money/domain/sms_import.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';

import '../../helpers.dart';

String _id(int n) => '00000000-0000-0000-0000-${n.toString().padLeft(12, '0')}';
final _t = DateTime.utc(2026, 12, 3, 10);
final _now = DateTime.utc(2026, 12, 4, 8);

CategoryRow _category(int n, {String? key}) => CategoryRow(
  id: _id(n),
  updatedAt: _t,
  deviceId: 'd1',
  key: key,
  name: 'Catégorie $n',
  type: CategoryType.expense,
  icon: 'x',
  color: 1,
  sortOrder: n,
);

PersonRow _person(int n, {DateTime? deletedAt}) => PersonRow(
  id: _id(100 + n),
  updatedAt: _t,
  deletedAt: deletedAt,
  deviceId: 'd1',
  name: 'Personne $n',
);

TransactionRow _transaction(int n, {String? categoryId, String? note}) =>
    TransactionRow(
      id: _id(200 + n),
      updatedAt: _t,
      deviceId: 'd1',
      type: TransactionType.expense,
      amountMinor: 500 * n,
      currency: 'XOF',
      date: LocalDate(2026, 12, 3),
      categoryId: categoryId ?? _id(1),
      note: note,
      source: TransactionSource.manual,
    );

DebtRow _debt(int n, {String? personId}) => DebtRow(
  id: _id(300 + n),
  updatedAt: _t,
  deviceId: 'd1',
  direction: DebtDirection.iOwe,
  personId: personId ?? _id(101),
  amountMinor: 1000 * n,
  currency: 'XOF',
  date: LocalDate(2026, 12, 1),
);

RepaymentRow _repayment(int n, {String? debtId}) => RepaymentRow(
  id: _id(400 + n),
  updatedAt: _t,
  deviceId: 'd1',
  debtId: debtId ?? _id(301),
  amountMinor: 100,
  currency: 'XOF',
  date: LocalDate(2026, 12, 2),
);

Snapshot _valid() => Snapshot(
  exportedAt: _t,
  deviceId: 'd1',
  categories: [_category(1, key: 'perso')],
  people: [
    _person(1),
    _person(2, deletedAt: _t),
  ],
  transactions: [_transaction(1)],
  debts: [_debt(1)],
  repayments: [_repayment(1)],
);

Matcher _invalid() => throwsA(
  isA<SnapshotException>().having(
    (e) => e.failure,
    'failure',
    SnapshotFailure.invalid,
  ),
);

void main() {
  group('validate', () {
    test('un snapshot cohérent est accepté', () {
      _valid().validate();
      Snapshot(exportedAt: _t, deviceId: 'd1').validate();
    });

    test('identifiant en double ou de mauvaise longueur', () {
      expect(
        () => Snapshot(
          exportedAt: _t,
          deviceId: 'd1',
          people: [_person(1), _person(1)],
        ).validate(),
        _invalid(),
      );
      expect(
        () => Snapshot(
          exportedAt: _t,
          deviceId: 'd1',
          people: [
            PersonRow(id: 'court', updatedAt: _t, deviceId: 'd1', name: 'A'),
          ],
        ).validate(),
        _invalid(),
      );
    });

    test('références cassées', () {
      final base = _valid();
      expect(
        () => Snapshot(
          exportedAt: _t,
          deviceId: 'd1',
          categories: base.categories,
          transactions: [_transaction(1, categoryId: _id(99))],
        ).validate(),
        _invalid(),
      );
      expect(
        () => Snapshot(
          exportedAt: _t,
          deviceId: 'd1',
          people: base.people,
          debts: [_debt(1, personId: _id(199))],
        ).validate(),
        _invalid(),
      );
      expect(
        () => Snapshot(
          exportedAt: _t,
          deviceId: 'd1',
          debts: base.debts,
          people: base.people,
          repayments: [_repayment(1, debtId: _id(399))],
        ).validate(),
        _invalid(),
      );
    });

    test('montant, devise, nom, clé de catégorie', () {
      final base = _valid();
      Snapshot with_({
        List<TransactionRow>? transactions,
        List<PersonRow>? people,
        List<CategoryRow>? categories,
      }) => Snapshot(
        exportedAt: _t,
        deviceId: 'd1',
        categories: categories ?? base.categories,
        people: people ?? const [],
        transactions: transactions ?? const [],
      );

      expect(
        () =>
            with_(transactions: [_transaction(1).copyWith(amountMinor: 0)])
                .validate(),
        _invalid(),
      );
      expect(
        () =>
            with_(transactions: [_transaction(1).copyWith(currency: 'XO')])
                .validate(),
        _invalid(),
      );
      expect(
        () => with_(people: [_person(1).copyWith(name: '')]).validate(),
        _invalid(),
      );
      expect(
        () => with_(
          categories: [
            _category(1, key: 'a'),
            _category(2, key: 'a'),
          ],
        ).validate(),
        _invalid(),
      );
    });

    test('l\'erreur ne dit rien du contenu', () {
      try {
        Snapshot(
          exportedAt: _t,
          deviceId: 'd1',
          people: [_person(1), _person(1)],
        ).validate();
      } on SnapshotException catch (error) {
        expect(error.toString(), 'SnapshotException(invalid)');
      }
    });
  });

  group('SnapshotRestorer', () {
    late AppDatabase db;
    late SnapshotRestorer restorer;
    late SnapshotExporter exporter;

    setUp(() {
      db = memoryDatabase();
      addTearDown(db.close);
      restorer = SnapshotRestorer(db);
      exporter = SnapshotExporter(db, now: () => _now);
    });

    Future<void> addLocalPerson() => db
        .into(db.people)
        .insert(
          PeopleCompanion.insert(
            id: _id(900),
            name: 'Locale',
            updatedAt: _t,
            deviceId: 'local',
          ),
        );

    test('hasUserData : base neuve, personne, catégorie modifiée', () async {
      expect(await restorer.hasUserData(), isFalse);

      await addLocalPerson();
      expect(await restorer.hasUserData(), isTrue);

      await (db.delete(db.people)).go();
      expect(await restorer.hasUserData(), isFalse);

      await (db.update(
        db.categories,
      )..where((t) => t.key.equals('food'))).write(
        CategoriesCompanion(
          name: const Value('Nourriture'),
          deviceId: const Value('local'),
          updatedAt: Value(_t),
        ),
      );
      expect(await restorer.hasUserData(), isTrue);
    });

    test('remplace les cinq tables, tombstones comprises', () async {
      await addLocalPerson();
      final snapshot = _valid();

      await restorer.apply(snapshot);

      final after = await exporter.export();
      expect(after.people, snapshot.people);
      expect(after.people.any((p) => p.deletedAt != null), isTrue);
      expect(after.transactions, snapshot.transactions);
      expect(after.debts, snapshot.debts);
      expect(after.repayments, snapshot.repayments);
      expect(after.categories.any((c) => c.id == _id(1)), isTrue);
    });

    test(
      'aller-retour : exporter puis restaurer redonne la même base',
      () async {
        await restorer.apply(_valid());
        final exported = await exporter.export();

        final other = memoryDatabase();
        addTearDown(other.close);
        await SnapshotRestorer(other)
            .apply(Snapshot.fromBytes(exported.toBytes()));
        final again = await SnapshotExporter(other, now: () => _now).export();

        expect(again.people, exported.people);
        expect(again.transactions, exported.transactions);
        expect(again.categories, exported.categories);
        expect(again.debts, exported.debts);
        expect(again.repayments, exported.repayments);
      },
    );

    test('sms_imports et app_meta ne sont pas touchés', () async {
      await db.writeMeta('reglage_local', 'valeur');
      await db
          .into(db.smsImports)
          .insert(
            SmsImportsCompanion.insert(
              id: _id(9),
              mobileOperator: MobileMoneyOperator.orangeMoney,
              country: 'BF',
              kind: MobileMoneyKind.transferSent,
              direction: MobileMoneyDirection.outgoing,
              amountMinor: 100,
              feesMinor: 0,
              currency: 'XOF',
              dedupKey: 'k',
              occurredAt: _t,
              receivedAt: _t,
              sender: 'OrangeMoney',
              parserVersion: 1,
              status: SmsImportStatus.pending,
              createdAt: _t,
            ),
          );

      await restorer.apply(_valid());

      expect(await db.readMeta('reglage_local'), 'valeur');
      expect(await db.select(db.smsImports).get(), hasLength(1));
    });

    test('snapshot incohérent : rien n\'est écrit', () async {
      await addLocalPerson();
      final before = await exporter.export();
      final bad = Snapshot(
        exportedAt: _t,
        deviceId: 'd1',
        transactions: [_transaction(1, categoryId: _id(99))],
      );

      await expectLater(restorer.apply(bad), _invalid());

      expect((await exporter.export()).toBytes(), before.toBytes());
    });

    test('erreur en cours d\'écriture : transaction annulée', () async {
      await addLocalPerson();
      final before = await exporter.export();
      // Passe le contrôle mais viole la contrainte de longueur de la base
      // (note de 1 à 200 caractères) : l'échec survient après les premières
      // insertions.
      final bad = Snapshot(
        exportedAt: _t,
        deviceId: 'd1',
        categories: [_category(1)],
        people: [_person(1)],
        transactions: [_transaction(1, note: 'x' * 201)],
      );

      await expectLater(restorer.apply(bad), throwsA(isA<Object>()));

      final after = await exporter.export();
      expect(after.toBytes(), before.toBytes());
      expect(after.people.single.name, 'Locale');
    });

    test('catégorie par défaut supprimée : pas recréée', () async {
      final foodId = defaultCategoryId('food');
      final deleted = CategoryRow(
        id: foodId,
        updatedAt: _t,
        deletedAt: _t,
        deviceId: 'd1',
        key: 'food',
        type: CategoryType.expense,
        icon: 'restaurant',
        color: 1,
        sortOrder: 0,
      );

      await restorer.apply(
        Snapshot(exportedAt: _t, deviceId: 'd1', categories: [deleted]),
      );

      final food = await (db.select(
        db.categories,
      )..where((t) => t.id.equals(foodId))).getSingle();
      expect(food.deletedAt, _t);
    });

    test('catégories par défaut absentes du snapshot : semées', () async {
      await restorer.apply(Snapshot(exportedAt: _t, deviceId: 'd1'));

      final categories = await db.select(db.categories).get();
      expect(categories, hasLength(defaultCategories.length));
      expect(categories.every((c) => c.deletedAt == null), isTrue);
      expect(await restorer.hasUserData(), isFalse);
    });

    test('le snapshot lu depuis des octets s\'applique', () async {
      final bytes = _valid().toBytes();
      expect(jsonDecode(utf8.decode(bytes)), isA<Map<String, Object?>>());

      await restorer.apply(Snapshot.fromBytes(bytes));

      expect(await restorer.hasUserData(), isTrue);
      expect((await exporter.export()).transactions, hasLength(1));
    });
  });
}
