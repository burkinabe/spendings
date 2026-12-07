import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/snapshot/snapshot.dart';
import 'package:spendings/data/snapshot/snapshot_exception.dart';
import 'package:spendings/data/snapshot/snapshot_exporter.dart';
import 'package:spendings/data/snapshot/snapshot_restorer.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';
import 'package:spendings/features/mobile_money/domain/sms_import.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';

import '../../helpers.dart';

String _id(int n) => '00000000-0000-0000-0000-${n.toString().padLeft(12, '0')}';
DateTime _at(int minute) => DateTime.utc(2026, 12, 5, 10, minute);
final _now = DateTime.utc(2026, 12, 5, 12);

CategoryRow _category(int n) => CategoryRow(
  id: _id(n),
  updatedAt: _at(0),
  deviceId: 'distant',
  name: 'Catégorie $n',
  type: CategoryType.expense,
  icon: 'x',
  color: 1,
  sortOrder: n,
);

PersonRow _person(
  int n, {
  int at = 0,
  String name = 'Distant',
  DateTime? deletedAt,
}) => PersonRow(
  id: _id(100 + n),
  updatedAt: _at(at),
  deletedAt: deletedAt,
  deviceId: 'distant',
  name: name,
);

TransactionRow _transaction(int n, {String? note}) => TransactionRow(
  id: _id(200 + n),
  updatedAt: _at(0),
  deviceId: 'distant',
  type: TransactionType.expense,
  amountMinor: 500,
  currency: 'XOF',
  date: LocalDate(2026, 12, 3),
  categoryId: _id(1),
  note: note,
  source: TransactionSource.manual,
);

DebtRow _debt(int n) => DebtRow(
  id: _id(300 + n),
  updatedAt: _at(0),
  deviceId: 'distant',
  direction: DebtDirection.iOwe,
  personId: _id(101),
  amountMinor: 1000,
  currency: 'XOF',
  date: LocalDate(2026, 12, 1),
);

Snapshot _remote({
  List<PersonRow>? people,
  List<TransactionRow>? transactions,
  List<DebtRow>? debts,
}) => Snapshot(
  exportedAt: _at(0),
  deviceId: 'distant',
  categories: [_category(1)],
  people: people ?? [_person(1)],
  transactions: transactions ?? [_transaction(1)],
  debts: debts ?? [_debt(1)],
);

Matcher _invalid() => throwsA(
  isA<SnapshotException>().having(
    (e) => e.failure,
    'failure',
    SnapshotFailure.invalid,
  ),
);

void main() {
  group('SnapshotRestorer.applyMerged', () {
    late AppDatabase db;
    late SnapshotRestorer restorer;
    late SnapshotExporter exporter;

    setUp(() {
      db = memoryDatabase();
      addTearDown(db.close);
      restorer = SnapshotRestorer(db);
      exporter = SnapshotExporter(db, now: () => _now);
    });

    Future<void> addLocalPerson(
      int n, {
      int at = 0,
      String name = 'Local',
      DateTime? deletedAt,
    }) => db
        .into(db.people)
        .insert(
          PeopleCompanion.insert(
            id: _id(100 + n),
            name: name,
            updatedAt: _at(at),
            deviceId: 'local',
            deletedAt: Value(deletedAt),
          ),
        );

    test('base vide : même résultat que apply', () async {
      final other = memoryDatabase();
      addTearDown(other.close);

      await restorer.applyMerged(_remote());
      await SnapshotRestorer(other).apply(_remote());

      final merged = await exporter.export();
      final applied = await SnapshotExporter(other, now: () => _now).export();
      expect(merged.categories, applied.categories);
      expect(merged.people, applied.people);
      expect(merged.transactions, applied.transactions);
      expect(merged.debts, applied.debts);
      expect(merged.repayments, applied.repayments);
    });

    test('une saisie locale absente du snapshot est conservée', () async {
      await addLocalPerson(7);

      await restorer.applyMerged(_remote());

      final people = (await exporter.export()).people;
      expect(people.map((p) => p.id), [_id(101), _id(107)]);
      expect(people.last.name, 'Local');
    });

    test('la version locale plus récente est conservée', () async {
      await addLocalPerson(1, at: 8, name: 'Locale récente');

      await restorer.applyMerged(_remote(people: [_person(1, at: 3)]));

      final person = (await exporter.export()).people.single;
      expect(person.name, 'Locale récente');
      expect(person.deviceId, 'local');
    });

    test('la version distante plus récente est appliquée', () async {
      await addLocalPerson(1, at: 2, name: 'Locale ancienne');

      await restorer.applyMerged(
        _remote(people: [_person(1, at: 6, name: 'Distante récente')]),
      );

      final person = (await exporter.export()).people.single;
      expect(person.name, 'Distante récente');
      expect(person.deviceId, 'distant');
    });

    test('un tombstone distant plus récent supprime la ligne locale', () async {
      await addLocalPerson(1, at: 2);

      await restorer.applyMerged(
        _remote(people: [_person(1, at: 6, deletedAt: _at(6))]),
      );

      final person = (await exporter.export()).people.single;
      expect(person.deletedAt, _at(6));
    });

    test('un tombstone local plus récent est conservé', () async {
      await addLocalPerson(1, at: 9, deletedAt: _at(9));

      await restorer.applyMerged(_remote(people: [_person(1, at: 3)]));

      final person = (await exporter.export()).people.single;
      expect(person.deletedAt, _at(9));
    });

    test('catégorie par défaut supprimée localement : pas recréée', () async {
      final foodId = defaultCategoryId('food');
      await (db.update(db.categories)..where((t) => t.id.equals(foodId))).write(
        CategoriesCompanion(
          deletedAt: Value(_at(5)),
          updatedAt: Value(_at(5)),
          deviceId: const Value('local'),
        ),
      );

      await restorer.applyMerged(_remote());

      final food = await (db.select(
        db.categories,
      )..where((t) => t.id.equals(foodId))).getSingle();
      expect(food.deletedAt, _at(5));
    });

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
              occurredAt: _at(0),
              receivedAt: _at(0),
              sender: 'OrangeMoney',
              parserVersion: 1,
              status: SmsImportStatus.pending,
              createdAt: _at(0),
            ),
          );

      await restorer.applyMerged(_remote());

      expect(await db.readMeta('reglage_local'), 'valeur');
      expect(await db.select(db.smsImports).get(), hasLength(1));
    });

    test('snapshot incohérent : rien n\'est écrit', () async {
      await addLocalPerson(7);
      final before = await exporter.export();
      final bad = Snapshot(
        exportedAt: _at(0),
        deviceId: 'distant',
        transactions: [_transaction(1)],
      );

      await expectLater(restorer.applyMerged(bad), _invalid());

      expect((await exporter.export()).toBytes(), before.toBytes());
    });

    test('erreur en cours d\'écriture : transaction annulée', () async {
      await addLocalPerson(7);
      final before = await exporter.export();
      // Passe le contrôle mais viole la contrainte de longueur de la base
      // (note de 1 à 200 caractères) : l'échec survient après les premières
      // insertions.
      final bad = _remote(transactions: [_transaction(1, note: 'x' * 201)]);

      await expectLater(restorer.applyMerged(bad), throwsA(isA<Object>()));

      final after = await exporter.export();
      expect(after.toBytes(), before.toBytes());
      expect(after.people.single.name, 'Local');
    });
    group('purge (étape 6.9)', () {
      final later = DateTime.utc(2027, 3, 15);

      test(
        'avec now : les tombstones périmés, locaux ou distants, partent',
        () async {
          await addLocalPerson(1, at: 5, deletedAt: _at(5));
          final remote = _remote(
            people: [
              _person(2, at: 5, deletedAt: _at(5)),
              _person(3),
            ],
            debts: const [],
          );

          await restorer.applyMerged(remote, now: later);

          expect((await exporter.export()).people.map((p) => p.id), [_id(103)]);
        },
      );

      test('avec now récent : tout est conservé', () async {
        await addLocalPerson(1, at: 5, deletedAt: _at(5));

        await restorer.applyMerged(_remote(), now: _now);

        expect((await exporter.export()).people, hasLength(1));
      });

      test('sans now : aucune purge', () async {
        await addLocalPerson(1, at: 5, deletedAt: _at(5));

        await restorer.applyMerged(_remote());

        expect((await exporter.export()).people, hasLength(1));
      });

      test('apply (restauration) ne purge jamais', () async {
        await restorer.apply(
          _remote(
            people: [_person(2, at: 5, deletedAt: _at(5))],
            debts: const [],
          ),
        );

        expect((await exporter.export()).people, hasLength(1));
      });
    });
  });
}
