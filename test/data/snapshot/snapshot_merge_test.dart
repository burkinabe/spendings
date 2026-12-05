import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/snapshot/snapshot.dart';
import 'package:spendings/data/snapshot/snapshot_exception.dart';
import 'package:spendings/data/snapshot/snapshot_merge.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';

String _id(int n) => '00000000-0000-0000-0000-${n.toString().padLeft(12, '0')}';
DateTime _at(int minute) => DateTime.utc(2026, 12, 4, 10, minute);

CategoryRow _category(
  int n, {
  int at = 0,
  String device = 'a',
  String? key,
  String? name,
  DateTime? deletedAt,
}) => CategoryRow(
  id: key == null ? _id(n) : defaultCategoryId(key),
  updatedAt: _at(at),
  deletedAt: deletedAt,
  deviceId: device,
  key: key,
  name: name ?? 'Catégorie $n',
  type: CategoryType.expense,
  icon: 'x',
  color: 1,
  sortOrder: n,
);

PersonRow _person(
  int n, {
  int at = 0,
  String device = 'a',
  String? name,
  DateTime? deletedAt,
}) => PersonRow(
  id: _id(100 + n),
  updatedAt: _at(at),
  deletedAt: deletedAt,
  deviceId: device,
  name: name ?? 'Personne $n',
);

TransactionRow _transaction(
  int n, {
  int at = 0,
  String device = 'a',
  String? categoryId,
  int amount = 500,
  DateTime? deletedAt,
}) => TransactionRow(
  id: _id(200 + n),
  updatedAt: _at(at),
  deletedAt: deletedAt,
  deviceId: device,
  type: TransactionType.expense,
  amountMinor: amount,
  currency: 'XOF',
  date: LocalDate(2026, 12, 3),
  categoryId: categoryId ?? _id(1),
  source: TransactionSource.manual,
);

DebtRow _debt(
  int n, {
  int at = 0,
  String device = 'a',
  String? personId,
  int amount = 1000,
  DateTime? deletedAt,
}) => DebtRow(
  id: _id(300 + n),
  updatedAt: _at(at),
  deletedAt: deletedAt,
  deviceId: device,
  direction: DebtDirection.iOwe,
  personId: personId ?? _id(101),
  amountMinor: amount,
  currency: 'XOF',
  date: LocalDate(2026, 12, 1),
);

RepaymentRow _repayment(
  int n, {
  int at = 0,
  String device = 'a',
  String? debtId,
  int amount = 100,
}) => RepaymentRow(
  id: _id(400 + n),
  updatedAt: _at(at),
  deviceId: device,
  debtId: debtId ?? _id(301),
  amountMinor: amount,
  currency: 'XOF',
  date: LocalDate(2026, 12, 2),
);

Snapshot _snap({
  String device = 'a',
  int exportedAt = 0,
  List<CategoryRow> categories = const [],
  List<PersonRow> people = const [],
  List<TransactionRow> transactions = const [],
  List<DebtRow> debts = const [],
  List<RepaymentRow> repayments = const [],
}) => Snapshot(
  exportedAt: _at(exportedAt),
  deviceId: device,
  categories: categories,
  people: people,
  transactions: transactions,
  debts: debts,
  repayments: repayments,
);

/// Le contenu des tables, sans les métadonnées (`exportedAt`, `deviceId`).
Object _content(Snapshot s) => [
  s.categories,
  s.people,
  s.transactions,
  s.debts,
  s.repayments,
];

void main() {
  group('mergeSnapshots', () {
    test('deux snapshots vides : résultat vide', () {
      final merged = mergeSnapshots(_snap(), _snap(device: 'b'));
      expect(_content(merged), _content(_snap()));
    });

    test('un côté vide : l\'autre est repris', () {
      final full = _snap(
        categories: [_category(1)],
        people: [_person(1)],
        transactions: [_transaction(1)],
        debts: [_debt(1)],
        repayments: [_repayment(1)],
      );
      expect(
        _content(mergeSnapshots(full, _snap(device: 'b'))),
        _content(full),
      );
      expect(
        _content(mergeSnapshots(_snap(device: 'b'), full)),
        _content(full),
      );
    });

    test('les métadonnées du résultat viennent du snapshot local', () {
      final merged = mergeSnapshots(
        _snap(device: 'local', exportedAt: 5),
        _snap(device: 'distant', exportedAt: 9),
      );
      expect(merged.deviceId, 'local');
      expect(merged.exportedAt, _at(5));
    });

    group('données différentes sur deux appareils', () {
      test('union des cinq tables avec références croisées', () {
        // Local : une personne et une dette ; distant : un remboursement de
        // cette dette, une transaction et une catégorie.
        final local = _snap(
          people: [_person(1)],
          debts: [_debt(1)],
          categories: [_category(1)],
        );
        final remote = _snap(
          device: 'b',
          repayments: [_repayment(1, device: 'b')],
          transactions: [_transaction(1, device: 'b')],
        );

        final merged = mergeSnapshots(local, remote);

        expect(merged.people.map((r) => r.id), [_id(101)]);
        expect(merged.debts.map((r) => r.id), [_id(301)]);
        expect(merged.repayments.map((r) => r.id), [_id(401)]);
        expect(merged.transactions.map((r) => r.id), [_id(201)]);
        expect(merged.categories.map((r) => r.id), [_id(1)]);
      });

      test('lignes triées par id', () {
        final merged = mergeSnapshots(
          _snap(people: [_person(3), _person(1)]),
          _snap(
            device: 'b',
            people: [_person(2, device: 'b')],
          ),
        );
        expect(merged.people.map((r) => r.id), [_id(101), _id(102), _id(103)]);
      });
    });

    group('conflits', () {
      test('modification concurrente : la plus récente gagne', () {
        final local = _snap(
          categories: [_category(1)],
          people: [_person(1, at: 2, name: 'Local')],
          transactions: [_transaction(1, at: 8, amount: 900)],
          debts: [_debt(1)],
        );
        final remote = _snap(
          device: 'b',
          categories: [_category(1)],
          people: [_person(1, at: 5, name: 'Distant', device: 'b')],
          transactions: [_transaction(1, at: 3, amount: 100, device: 'b')],
          debts: [_debt(1)],
        );

        final merged = mergeSnapshots(local, remote);

        expect(merged.people.single.name, 'Distant');
        expect(merged.transactions.single.amountMinor, 900);
      });

      test('suppression concurrente : le tombstone le plus récent gagne', () {
        final local = _snap(people: [_person(1, at: 3, deletedAt: _at(3))]);
        final remote = _snap(
          device: 'b',
          people: [_person(1, at: 6, device: 'b', name: 'Modifiée')],
        );

        // Modification distante plus récente : la personne est ressuscitée.
        expect(mergeSnapshots(local, remote).people.single.deletedAt, isNull);

        final newerDeletion = _snap(
          device: 'b',
          people: [_person(1, at: 9, device: 'b', deletedAt: _at(9))],
        );
        final merged = mergeSnapshots(
          _snap(people: [_person(1, at: 6, name: 'Modifiée')]),
          newerDeletion,
        );
        expect(merged.people.single.deletedAt, _at(9));
      });

      test('suppression d\'un côté seulement : tombstone conservé', () {
        final merged = mergeSnapshots(
          _snap(people: [_person(1, at: 4, deletedAt: _at(4))]),
          _snap(device: 'b'),
        );
        expect(merged.people.single.deletedAt, _at(4));
      });

      test('égalité d\'updatedAt : le deviceId le plus grand gagne', () {
        final merged = mergeSnapshots(
          _snap(people: [_person(1, at: 3, name: 'A')]),
          _snap(
            device: 'b',
            people: [_person(1, at: 3, device: 'b', name: 'B')],
          ),
        );
        expect(merged.people.single.name, 'B');
        expect(merged.people.single.deviceId, 'b');
      });
    });

    test('catégorie par défaut sur les deux appareils : une seule ligne', () {
      final merged = mergeSnapshots(
        _snap(categories: [_category(1, key: otherExpenseKey)]),
        _snap(
          device: 'b',
          categories: [_category(1, key: otherExpenseKey, device: 'b')],
        ),
      );
      expect(merged.categories, hasLength(1));
      expect(merged.categories.single.key, otherExpenseKey);
    });

    test('catégorie par défaut supprimée sur un appareil : non recréée', () {
      final merged = mergeSnapshots(
        _snap(categories: [_category(1, key: otherExpenseKey)]),
        _snap(
          device: 'b',
          categories: [
            _category(
              1,
              key: otherExpenseKey,
              at: 5,
              device: 'b',
              deletedAt: _at(5),
            ),
          ],
        ),
      );
      expect(merged.categories.single.deletedAt, _at(5));
    });

    group('aucune cascade', () {
      test('supprimer une personne ne supprime pas ses dettes', () {
        final merged = mergeSnapshots(
          _snap(people: [_person(1)], debts: [_debt(1)]),
          _snap(
            device: 'b',
            people: [_person(1, at: 5, device: 'b', deletedAt: _at(5))],
            debts: [_debt(1)],
          ),
        );
        expect(merged.people.single.deletedAt, isNotNull);
        expect(merged.debts.single.deletedAt, isNull);
      });
    });

    group('propriétés', () {
      final a = _snap(
        categories: [_category(1), _category(2, at: 4)],
        people: [
          _person(1, at: 2, name: 'A1'),
          _person(2),
        ],
        transactions: [_transaction(1, at: 3, amount: 111)],
        debts: [_debt(1)],
        repayments: [_repayment(1)],
      );
      final b = _snap(
        device: 'b',
        categories: [_category(2, at: 6, device: 'b', name: 'B2')],
        people: [
          _person(1, at: 5, device: 'b', name: 'B1'),
          _person(3, device: 'b'),
        ],
        transactions: [
          _transaction(1, at: 3, device: 'b', amount: 222),
          _transaction(2, device: 'b'),
        ],
        debts: [_debt(1, at: 7, device: 'b', amount: 4000)],
        repayments: [_repayment(1, at: 1, device: 'b', amount: 7)],
      );
      final c = _snap(
        device: 'c',
        categories: [_category(1, at: 2, device: 'c', name: 'C1')],
        people: [_person(2, at: 8, device: 'c', deletedAt: _at(8))],
        transactions: [_transaction(1, at: 3, device: 'c', amount: 333)],
        debts: [_debt(2, device: 'c')],
        repayments: [_repayment(2, device: 'c')],
      );

      test('commutativité : mêmes lignes en inversant les rôles', () {
        expect(_content(mergeSnapshots(a, b)), _content(mergeSnapshots(b, a)));
        expect(_content(mergeSnapshots(a, c)), _content(mergeSnapshots(c, a)));
      });

      test('idempotence : fusionner un snapshot avec lui-même', () {
        expect(_content(mergeSnapshots(a, a)), _content(a));
        final ab = mergeSnapshots(a, b);
        expect(_content(mergeSnapshots(ab, b)), _content(ab));
        expect(_content(mergeSnapshots(ab, a)), _content(ab));
      });

      test('associativité sur trois appareils', () {
        expect(
          _content(mergeSnapshots(mergeSnapshots(a, b), c)),
          _content(mergeSnapshots(a, mergeSnapshots(b, c))),
        );
      });

      test('les entrées ne sont pas modifiées', () {
        final aBytes = a.toBytes();
        final bBytes = b.toBytes();
        mergeSnapshots(a, b);
        expect(a.toBytes(), aBytes);
        expect(b.toBytes(), bBytes);
      });
    });

    group('incohérence du résultat', () {
      Matcher invalid() => throwsA(
        isA<SnapshotException>().having(
          (e) => e.failure,
          'failure',
          SnapshotFailure.invalid,
        ),
      );

      test('référence cassée : SnapshotException sans contenu', () {
        // La dette distante référence une personne absente des deux côtés.
        final remote = _snap(
          device: 'b',
          debts: [_debt(1, personId: _id(999), device: 'b')],
        );
        expect(() => mergeSnapshots(_snap(), remote), invalid());

        try {
          mergeSnapshots(_snap(), remote);
        } on SnapshotException catch (e) {
          expect(e.toString(), isNot(contains(_id(999))));
        }
      });

      test('montant invalide hérité d\'un côté : refusé', () {
        final remote = _snap(
          device: 'b',
          categories: [_category(1)],
          transactions: [_transaction(1, amount: 0, device: 'b')],
        );
        expect(() => mergeSnapshots(_snap(), remote), invalid());
      });
    });
  });

  group('périmètre (étape 6.5)', () {
    Iterable<File> libFiles() =>
        Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'));
    String norm(File f) => f.path.replaceAll(r'\', '/');

    test("la fusion n'est utilisée que par les snapshots et la synchro", () {
      final offenders = [
        for (final f in libFiles())
          if (!norm(f).contains('lib/data/snapshot/') &&
              !norm(f)
                  .endsWith('lib/features/account/data/sync_service.dart') &&
              (f.readAsStringSync().contains('mergeSnapshots') ||
                  f.readAsStringSync().contains('mergeRows')))
            norm(f),
      ];
      expect(offenders, isEmpty);
    });

    test('la fusion ne dépend ni de Drive, ni du compte, ni de la base', () {
      final source = File('lib/data/snapshot/snapshot_merge.dart')
          .readAsStringSync();
      final imports = RegExp(
        r'^import .*$',
        multiLine: true,
      ).allMatches(source).map((m) => m.group(0)!).toList();
      expect(imports, hasLength(2));
      for (final line in imports) {
        expect(
          line,
          anyOf(
            contains('snapshot.dart'),
            contains('snapshot_validation.dart'),
          ),
        );
      }
    });
  });
}
