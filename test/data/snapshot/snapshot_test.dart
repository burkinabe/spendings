import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/snapshot/snapshot.dart';
import 'package:spendings/data/snapshot/snapshot_exception.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';

String _id(int n) => '00000000-0000-0000-0000-${n.toString().padLeft(12, '0')}';
final _t = DateTime.utc(2026, 12, 3, 10);

PersonRow _person(int n, {DateTime? deletedAt}) => PersonRow(
  id: _id(n),
  updatedAt: _t,
  deletedAt: deletedAt,
  deviceId: 'd1',
  name: 'Personne $n',
  phone: n.isEven ? '+22670000000' : null,
);

Snapshot _full() => Snapshot(
  exportedAt: _t,
  deviceId: 'd1',
  categories: [
    CategoryRow(
      id: _id(1),
      updatedAt: _t,
      deviceId: 'd1',
      key: 'food',
      type: CategoryType.expense,
      icon: 'restaurant',
      color: 0xFF00AA00,
      sortOrder: 0,
    ),
  ],
  people: [
    _person(1),
    _person(2, deletedAt: _t),
  ],
  transactions: [
    TransactionRow(
      id: _id(1),
      updatedAt: _t,
      deviceId: 'd1',
      type: TransactionType.expense,
      amountMinor: 2500,
      currency: 'XOF',
      date: LocalDate(2026, 12, 3),
      categoryId: _id(1),
      note: 'Marché',
      source: TransactionSource.manual,
    ),
  ],
  debts: [
    DebtRow(
      id: _id(1),
      updatedAt: _t,
      deviceId: 'd1',
      direction: DebtDirection.iOwe,
      personId: _id(1),
      amountMinor: 10000,
      currency: 'XOF',
      date: LocalDate(2026, 12, 1),
      dueDate: LocalDate(2026, 12, 31),
    ),
  ],
  repayments: [
    RepaymentRow(
      id: _id(1),
      updatedAt: _t,
      deviceId: 'd1',
      debtId: _id(1),
      amountMinor: 2000,
      currency: 'XOF',
      date: LocalDate(2026, 12, 2),
    ),
  ],
);

Uint8List _bytesOf(Object? document) =>
    Uint8List.fromList(utf8.encode(jsonEncode(document)));

Map<String, Object?> _document() =>
    jsonDecode(utf8.decode(_full().toBytes())) as Map<String, Object?>;

Matcher _failure(SnapshotFailure failure) => throwsA(
  isA<SnapshotException>().having((e) => e.failure, 'failure', failure),
);

void main() {
  group('toBytes / fromBytes', () {
    test('aller-retour complet, tombstones comprises', () {
      final snapshot = _full();
      final back = Snapshot.fromBytes(snapshot.toBytes());

      expect(back, snapshot);
      expect(back.people.last.deletedAt, _t);
    });

    test('base vide : snapshot valide avec des listes vides', () {
      final empty = Snapshot(exportedAt: _t, deviceId: 'd1');
      final back = Snapshot.fromBytes(empty.toBytes());

      expect(back, empty);
      final data = (_documentOf(empty)['data']! as Map<String, Object?>);
      expect(data.keys, [
        'categories',
        'people',
        'transactions',
        'debts',
        'repayments',
      ]);
      expect(data.values.every((v) => (v as List).isEmpty), isTrue);
    });

    test('enveloppe : version, date UTC et appareil', () {
      final document = _document();

      expect(document['schemaVersion'], 1);
      expect(document['exportedAt'], '2026-12-03T10:00:00.000Z');
      expect(document['deviceId'], 'd1');
      expect(document.keys.toList(), [
        'schemaVersion',
        'exportedAt',
        'deviceId',
        'data',
      ]);
    });

    test('déterministe : mêmes octets, quel que soit l\'ordre des lignes', () {
      final a = Snapshot(
        exportedAt: _t,
        deviceId: 'd1',
        people: [_person(3), _person(1), _person(2)],
      );
      final b = Snapshot(
        exportedAt: _t,
        deviceId: 'd1',
        people: [_person(1), _person(2), _person(3)],
      );

      expect(a.toBytes(), b.toBytes());
      expect(a.toBytes(), a.toBytes());
      final ids = ((_documentOf(a)['data']! as Map)['people']! as List)
          .map((p) => (p as Map)['id'])
          .toList();
      expect(ids, [_id(1), _id(2), _id(3)]);
    });

    test('la date d\'export locale est écrite en UTC', () {
      final local = Snapshot(
        exportedAt: DateTime.utc(2026, 12, 3, 10).toLocal(),
        deviceId: 'd1',
      );
      expect(_documentOf(local)['exportedAt'], '2026-12-03T10:00:00.000Z');
    });

    test('les caractères accentués et spéciaux sont conservés', () {
      final snapshot = Snapshot(
        exportedAt: _t,
        deviceId: 'd1',
        people: [
          PersonRow(
            id: _id(1),
            updatedAt: _t,
            deviceId: 'd1',
            name: 'Aïssata « Zoé » 😀',
          ),
        ],
      );
      expect(Snapshot.fromBytes(snapshot.toBytes()), snapshot);
    });
  });

  group('lecture', () {
    test('champs inconnus ignorés (enveloppe, données, lignes)', () {
      final document = _document()
        ..['futur'] = 1
        ..['data'] = {
          ...(_document()['data']! as Map<String, Object?>),
          'autre': <Object?>[],
        };
      final back = Snapshot.fromBytes(_bytesOf(document));

      expect(back, _full());
    });

    test('schemaVersion plus récent : version non prise en charge', () {
      expect(
        () => Snapshot.fromBytes(_bytesOf(_document()..['schemaVersion'] = 2)),
        _failure(SnapshotFailure.unsupportedVersion),
      );
    });

    test(
      'schemaVersion absent, 0 ou négatif : version non prise en charge',
      () {
        expect(
          () => Snapshot.fromBytes(
            _bytesOf(_document()..remove('schemaVersion')),
          ),
          _failure(SnapshotFailure.unsupportedVersion),
        );
        for (final version in [0, -1]) {
          expect(
            () => Snapshot.fromBytes(
              _bytesOf(_document()..['schemaVersion'] = version),
            ),
            _failure(SnapshotFailure.unsupportedVersion),
          );
        }
      },
    );

    test('schemaVersion de mauvais type : invalide', () {
      expect(
        () =>
            Snapshot.fromBytes(_bytesOf(_document()..['schemaVersion'] = '1')),
        _failure(SnapshotFailure.invalid),
      );
    });

    test('octets non JSON, non UTF-8 ou vides : invalide', () {
      for (final bytes in [
        Uint8List.fromList(utf8.encode('pas du json')),
        Uint8List.fromList([0xff, 0xfe, 0x00]),
        Uint8List(0),
      ]) {
        expect(
          () => Snapshot.fromBytes(bytes),
          _failure(SnapshotFailure.invalid),
        );
      }
    });

    test('racine qui n\'est pas un objet : invalide', () {
      expect(
        () => Snapshot.fromBytes(_bytesOf([1, 2])),
        _failure(SnapshotFailure.invalid),
      );
    });

    test('table, enveloppe ou ligne défectueuse : invalide', () {
      final noData = _document()..remove('data');
      final noPeople = _document();
      (noPeople['data']! as Map<String, Object?>).remove('people');
      final data = Map<String, Object?>.of(
        _document()['data']! as Map<String, Object?>,
      );
      final badRow = _document()
        ..['data'] = {
          ...data,
          'people': [
            {'id': 5},
          ],
        };
      final noDevice = _document()..remove('deviceId');
      final badDate = _document()..['exportedAt'] = 'hier';

      for (final document in [noData, noPeople, badRow, noDevice, badDate]) {
        expect(
          () => Snapshot.fromBytes(_bytesOf(document)),
          _failure(SnapshotFailure.invalid),
        );
      }
    });

    test('l\'erreur ne reprend aucun contenu', () {
      try {
        Snapshot.fromBytes(
          Uint8List.fromList(utf8.encode('{"people": "Awa secrète"')),
        );
      } on SnapshotException catch (error) {
        expect(error.toString(), isNot(contains('Awa')));
      }
    });
  });
}

Map<String, Object?> _documentOf(Snapshot snapshot) =>
    jsonDecode(utf8.decode(snapshot.toBytes())) as Map<String, Object?>;
