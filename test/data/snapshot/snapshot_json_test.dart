import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/snapshot/snapshot.dart';
import 'package:spendings/data/snapshot/snapshot_exception.dart';
import 'package:spendings/data/snapshot/snapshot_json.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';

const _id = '11111111-1111-1111-1111-111111111111';
final _t = DateTime.utc(2026, 12, 3, 10, 30);

Matcher _invalid() => throwsA(
  isA<SnapshotException>().having(
    (e) => e.failure,
    'failure',
    SnapshotFailure.invalid,
  ),
);

void main() {
  group('aller-retour par table', () {
    test('catégorie (avec archivage et suppression)', () {
      final row = CategoryRow(
        id: _id,
        updatedAt: _t,
        deletedAt: _t,
        deviceId: 'd1',
        key: 'food',
        name: null,
        type: CategoryType.expense,
        icon: 'restaurant',
        color: 0xFF112233,
        sortOrder: 3,
        archivedAt: _t,
      );
      expect(categoryFromJson(JsonReader.of(categoryToJson(row))), row);
    });

    test('personne sans téléphone', () {
      final row = PersonRow(
        id: _id,
        updatedAt: _t,
        deviceId: 'd1',
        name: 'Awa',
      );
      expect(personFromJson(JsonReader.of(personToJson(row))), row);
    });

    test('transaction SMS avec référence', () {
      final row = TransactionRow(
        id: _id,
        updatedAt: _t,
        deviceId: 'd1',
        type: TransactionType.income,
        amountMinor: 12500,
        currency: 'XOF',
        date: LocalDate(2026, 12, 3),
        categoryId: _id,
        note: 'é « note »',
        source: TransactionSource.sms,
        externalRef: 'MP123',
      );
      expect(transactionFromJson(JsonReader.of(transactionToJson(row))), row);
    });

    test('dette avec échéance', () {
      final row = DebtRow(
        id: _id,
        updatedAt: _t,
        deviceId: 'd1',
        direction: DebtDirection.owedToMe,
        personId: _id,
        amountMinor: 50000,
        currency: 'XOF',
        date: LocalDate(2026, 11, 1),
        dueDate: LocalDate(2026, 12, 31),
      );
      expect(debtFromJson(JsonReader.of(debtToJson(row))), row);
    });

    test('remboursement', () {
      final row = RepaymentRow(
        id: _id,
        updatedAt: _t,
        deviceId: 'd1',
        debtId: _id,
        amountMinor: 1000,
        currency: 'XOF',
        date: LocalDate(2026, 12, 2),
      );
      expect(repaymentFromJson(JsonReader.of(repaymentToJson(row))), row);
    });
  });

  group('format', () {
    test('dates en UTC avec Z, jours civils, montants entiers, null', () {
      final json = transactionToJson(
        TransactionRow(
          id: _id,
          updatedAt: DateTime.utc(2026, 12, 3, 10, 30),
          deviceId: 'd1',
          type: TransactionType.expense,
          amountMinor: 700,
          currency: 'XOF',
          date: LocalDate(2026, 1, 5),
          categoryId: _id,
          source: TransactionSource.manual,
        ),
      );
      expect(json['updatedAt'], '2026-12-03T10:30:00.000Z');
      expect(json['date'], '2026-01-05');
      expect(json['amountMinor'], 700);
      expect(json.containsKey('deletedAt'), isTrue);
      expect(json['deletedAt'], isNull);
    });

    test('une date locale est exportée en UTC', () {
      final local = DateTime.utc(2026, 12, 3, 10).toLocal();
      expect(utcText(local), '2026-12-03T10:00:00.000Z');
    });

    test('ordre des clés fixe', () {
      final json = personToJson(
        PersonRow(id: _id, updatedAt: _t, deviceId: 'd1', name: 'Awa'),
      );
      expect(json.keys.toList(), [
        'id',
        'updatedAt',
        'deletedAt',
        'deviceId',
        'name',
        'phone',
      ]);
    });
  });

  group('lecture stricte', () {
    Map<String, Object?> valid() => personToJson(
      PersonRow(id: _id, updatedAt: _t, deviceId: 'd1', name: 'Awa'),
    );

    test('champ manquant', () {
      final json = valid()..remove('name');
      expect(() => personFromJson(JsonReader.of(json)), _invalid());
    });

    test('mauvais type', () {
      final json = valid()..['name'] = 12;
      expect(() => personFromJson(JsonReader.of(json)), _invalid());
    });

    test('date sans fuseau ou illisible', () {
      expect(
        () => personFromJson(
          JsonReader.of(valid()..['updatedAt'] = '2026-12-03T10:00:00'),
        ),
        _invalid(),
      );
      expect(
        () => personFromJson(JsonReader.of(valid()..['updatedAt'] = 'hier')),
        _invalid(),
      );
    });

    test('énumération inconnue et jour invalide', () {
      final tx = transactionToJson(
        TransactionRow(
          id: _id,
          updatedAt: _t,
          deviceId: 'd1',
          type: TransactionType.expense,
          amountMinor: 1,
          currency: 'XOF',
          date: LocalDate(2026, 1, 5),
          categoryId: _id,
          source: TransactionSource.manual,
        ),
      );
      expect(
        () => transactionFromJson(JsonReader.of({...tx, 'type': 'autre'})),
        _invalid(),
      );
      expect(
        () => transactionFromJson(JsonReader.of({...tx, 'date': '2026-02-30'})),
        _invalid(),
      );
      expect(
        () => transactionFromJson(JsonReader.of({...tx, 'amountMinor': '1'})),
        _invalid(),
      );
    });

    test('sens de dette inconnu', () {
      final json = debtToJson(
        DebtRow(
          id: _id,
          updatedAt: _t,
          deviceId: 'd1',
          direction: DebtDirection.iOwe,
          personId: _id,
          amountMinor: 1,
          currency: 'XOF',
          date: LocalDate(2026, 1, 5),
        ),
      );
      expect(
        () => debtFromJson(JsonReader.of({...json, 'direction': 'x'})),
        _invalid(),
      );
    });

    test('un objet n\'est pas une liste', () {
      expect(() => JsonReader.of(<Object?>[]), _invalid());
      expect(() => JsonReader.of(null), _invalid());
    });

    test('champs inconnus ignorés', () {
      final json = valid()..['futur'] = true;
      expect(personFromJson(JsonReader.of(json)).name, 'Awa');
    });

    test('l\'erreur ne contient pas le contenu', () {
      try {
        personFromJson(JsonReader.of(valid()..['name'] = 12));
      } on SnapshotException catch (error) {
        expect(error.toString(), 'SnapshotException(invalid)');
      }
    });
  });

  group('Snapshot', () {
    test('égalité par valeur et toString sans données', () {
      final person = PersonRow(
        id: _id,
        updatedAt: _t,
        deviceId: 'd1',
        name: 'Awa Secrète',
      );
      final a = Snapshot(exportedAt: _t, deviceId: 'd1', people: [person]);
      final b = Snapshot(exportedAt: _t, deviceId: 'd1', people: [person]);

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.toString(), isNot(contains('Awa')));
      expect(a.toString(), contains('people: 1'));
      expect(snapshotFormatVersion, 1);
    });
  });
}
