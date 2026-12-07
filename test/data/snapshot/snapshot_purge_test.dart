import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/snapshot/snapshot.dart';
import 'package:spendings/data/snapshot/snapshot_purge.dart';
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
  DateTime? deletedAt,
}) => RepaymentRow(
  id: _id(400 + n),
  updatedAt: _at(at),
  deletedAt: deletedAt,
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

final _now = DateTime.utc(2026, 12, 9, 12);

/// Suppression il y a [days] jours (et [extra] pour le seuil exact).
DateTime _ago(int days, {Duration extra = Duration.zero}) =>
    _now.subtract(Duration(days: days)).subtract(extra);

Snapshot _purge(Snapshot s) => purgeTombstones(s, now: _now);

void main() {
  group('seuil', () {
    test('91 jours : purgé', () {
      final s = _snap(people: [_person(1, deletedAt: _ago(91))]);
      expect(_purge(s).people, isEmpty);
    });

    test('90 jours pile : conservé (strictement plus ancien)', () {
      final s = _snap(people: [_person(1, deletedAt: _ago(90))]);
      expect(_purge(s).people, hasLength(1));
    });

    test('90 jours et une seconde : purgé', () {
      final s = _snap(
        people: [
          _person(1, deletedAt: _ago(90, extra: const Duration(seconds: 1))),
        ],
      );
      expect(_purge(s).people, isEmpty);
    });

    test('89 jours : conservé', () {
      final s = _snap(people: [_person(1, deletedAt: _ago(89))]);
      expect(_purge(s).people, hasLength(1));
    });

    test('date de suppression future : jamais périmée', () {
      final s = _snap(
        people: [_person(1, deletedAt: _now.add(const Duration(days: 400)))],
      );
      expect(_purge(s).people, hasLength(1));
    });

    test('durée personnalisée', () {
      final s = _snap(people: [_person(1, deletedAt: _ago(10))]);
      expect(
        purgeTombstones(
          s,
          now: _now,
          retention: const Duration(days: 7),
        ).people,
        isEmpty,
      );
    });

    test("l'heure locale ne change rien (comparaison en UTC)", () {
      final s = _snap(people: [_person(1, deletedAt: _ago(91).toLocal())]);
      expect(_purge(s).people, isEmpty);
    });
  });

  group('lignes actives', () {
    test('jamais purgées, quel que soit leur âge', () {
      final s = _snap(
        categories: [_category(1, at: 0)],
        people: [_person(1, at: 0)],
        transactions: [_transaction(1, at: 0)],
        debts: [_debt(1, at: 0)],
        repayments: [_repayment(1, at: 0)],
      );
      expect(_purge(s), s);
    });
  });

  group('chaque table', () {
    test('transaction périmée purgée', () {
      final s = _snap(
        categories: [_category(1)],
        transactions: [
          _transaction(1, deletedAt: _ago(100)),
          _transaction(2, deletedAt: _ago(10)),
          _transaction(3),
        ],
      );
      expect(_purge(s).transactions.map((t) => t.id), [_id(202), _id(203)]);
    });

    test('remboursement périmé purgé, dette conservée', () {
      final s = _snap(
        people: [_person(1)],
        debts: [_debt(1)],
        repayments: [
          _repayment(1, deletedAt: _ago(100)),
          _repayment(2, deletedAt: _ago(5)),
        ],
      );
      final purged = _purge(s);
      expect(purged.repayments.map((r) => r.id), [_id(402)]);
      expect(purged.debts, hasLength(1));
    });

    test('catégorie utilisateur périmée et sans transaction : purgée', () {
      final s = _snap(
        categories: [
          _category(1),
          _category(2, deletedAt: _ago(100)),
        ],
      );
      expect(_purge(s).categories.map((c) => c.id), [_id(1)]);
    });
  });

  group('références', () {
    test('dette périmée avec tous ses remboursements périmés : tout part', () {
      final old = _ago(100);
      final s = _snap(
        people: [_person(1)],
        debts: [_debt(1, deletedAt: old)],
        repayments: [
          _repayment(1, deletedAt: old),
          _repayment(2, deletedAt: old),
        ],
      );
      final purged = _purge(s);
      expect(purged.debts, isEmpty);
      expect(purged.repayments, isEmpty);
      expect(purged.people, hasLength(1));
    });

    test('dette périmée gardée par un remboursement récent', () {
      final s = _snap(
        people: [_person(1)],
        debts: [_debt(1, deletedAt: _ago(100))],
        repayments: [
          _repayment(1, deletedAt: _ago(100)),
          _repayment(2, deletedAt: _ago(5)),
        ],
      );
      final purged = _purge(s);
      expect(purged.debts.map((d) => d.id), [_id(301)]);
      expect(purged.repayments.map((r) => r.id), [_id(402)]);
    });

    test('dette périmée gardée par un remboursement actif', () {
      final s = _snap(
        people: [_person(1)],
        debts: [_debt(1, deletedAt: _ago(100))],
        repayments: [_repayment(1)],
      );
      expect(_purge(s).debts, hasLength(1));
    });

    test('chaîne : remboursement → dette → personne', () {
      final old = _ago(100);
      final s = _snap(
        people: [_person(1, deletedAt: old)],
        debts: [_debt(1, deletedAt: old)],
        repayments: [_repayment(1, deletedAt: old)],
      );
      final purged = _purge(s);
      expect(purged.people, isEmpty);
      expect(purged.debts, isEmpty);
      expect(purged.repayments, isEmpty);
    });

    test('personne périmée gardée par une dette vivante', () {
      final s = _snap(
        people: [_person(1, deletedAt: _ago(100))],
        debts: [_debt(1)],
      );
      expect(_purge(s).people, hasLength(1));
    });

    test('personne périmée gardée par une dette périmée elle-même gardée', () {
      final old = _ago(100);
      final s = _snap(
        people: [_person(1, deletedAt: old)],
        debts: [_debt(1, deletedAt: old)],
        repayments: [_repayment(1)],
      );
      final purged = _purge(s);
      expect(purged.people, hasLength(1));
      expect(purged.debts, hasLength(1));
    });

    test('catégorie périmée gardée par une transaction', () {
      final s = _snap(
        categories: [_category(1, deletedAt: _ago(100))],
        transactions: [_transaction(1)],
      );
      expect(_purge(s).categories, hasLength(1));
    });

    test('catégorie périmée avec transaction périmée : les deux partent', () {
      final old = _ago(100);
      final s = _snap(
        categories: [_category(1, deletedAt: old)],
        transactions: [_transaction(1, deletedAt: old)],
      );
      final purged = _purge(s);
      expect(purged.categories, isEmpty);
      expect(purged.transactions, isEmpty);
    });
  });

  group('catégories par défaut', () {
    test('tombstone ancien conservé', () {
      final s = _snap(
        categories: [_category(1, key: 'food', deletedAt: _ago(500))],
      );
      expect(_purge(s).categories, hasLength(1));
    });

    test('catégorie de l\'utilisateur au même âge : purgée', () {
      final s = _snap(
        categories: [
          _category(1, key: 'food', deletedAt: _ago(500)),
          _category(2, deletedAt: _ago(500)),
        ],
      );
      expect(_purge(s).categories.map((c) => c.key), ['food']);
    });
  });

  group('contrat', () {
    final mixed = _snap(
      categories: [
        _category(1),
        _category(2, deletedAt: _ago(100)),
        _category(3, key: 'food', deletedAt: _ago(100)),
      ],
      people: [
        _person(1),
        _person(2, deletedAt: _ago(100)),
      ],
      transactions: [
        _transaction(1),
        _transaction(2, deletedAt: _ago(100)),
      ],
      debts: [
        _debt(1),
        _debt(2, personId: _id(102), deletedAt: _ago(100)),
      ],
      repayments: [
        _repayment(1),
        _repayment(2, debtId: _id(302), deletedAt: _ago(100)),
      ],
    );

    test('idempotente', () {
      final once = _purge(mixed);
      expect(_purge(once), once);
    });

    test("ne modifie ni l'entrée ni les métadonnées d'export", () {
      final before = _snap(
        categories: [...mixed.categories],
        people: [...mixed.people],
        transactions: [...mixed.transactions],
        debts: [...mixed.debts],
        repayments: [...mixed.repayments],
      );
      final purged = _purge(mixed);
      expect(mixed, before);
      expect(purged.exportedAt, mixed.exportedAt);
      expect(purged.deviceId, mixed.deviceId);
    });

    test('ne garde que des lignes qui se référencent entre elles', () {
      final purged = _purge(mixed);
      // `_purge` valide déjà le résultat ; on vérifie en plus les effectifs.
      expect(purged.categories, hasLength(2));
      expect(purged.people, hasLength(1));
      expect(purged.transactions, hasLength(1));
      expect(purged.debts, hasLength(1));
      expect(purged.repayments, hasLength(1));
    });

    test('snapshot vide', () {
      expect(_purge(_snap()), _snap());
    });
  });

  group('périmètre (étape 6.9)', () {
    Iterable<File> libFiles() =>
        Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'));
    String norm(File f) => f.path.replaceAll(r'\', '/');

    test("la purge n'est utilisée que par les snapshots et la synchro", () {
      final offenders = [
        for (final f in libFiles())
          if (!norm(f).contains('lib/data/snapshot/') &&
              !norm(f)
                  .endsWith('lib/features/account/data/sync_service.dart') &&
              f.readAsStringSync().contains('purgeTombstones'))
            norm(f),
      ];
      expect(offenders, isEmpty);
    });

    test('la purge ne dépend ni de Drive, ni du compte, ni de la base', () {
      final source = File('lib/data/snapshot/snapshot_purge.dart')
          .readAsStringSync();
      final imports = RegExp(
        r'^import .*$',
        multiLine: true,
      ).allMatches(source).map((m) => m.group(0)!).toList();
      expect(imports, [
        "import 'snapshot.dart';",
        "import 'snapshot_validation.dart';",
      ]);
    });
  });
}
