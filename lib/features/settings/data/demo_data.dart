import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock.dart';
import '../../../core/local_date.dart';
import '../../../data/database/app_database.dart';
import '../../../data/database/database_providers.dart';
import '../../categories/data/default_categories.dart';
import '../../transactions/domain/transaction.dart';

/// Vrai dans un build de débogage ; remplaçable dans les tests.
final isDebugBuildProvider = Provider<bool>((ref) => kDebugMode);

/// Données de démo pour vérifier la liste à la main (débogage uniquement).
///
/// Génération déterministe (graine fixe, D9 et D10 de la phase 1.3) ; IDs
/// UUID v5 dérivés de `demo:<n>` (dépenses) et `demo-income:<n>` (revenus,
/// D8 de la phase 1.4) : régénérer n'ajoute rien, et la suppression
/// n'efface que ces lignes.
class DemoDataService {
  DemoDataService(this._db, this._now);

  final AppDatabase _db;
  final DateTime Function() _now;

  static const _seed = 42;
  static const _days = 183;

  /// Plus grand nombre possible de dépenses générées (4 par jour au plus).
  static const maxCount = _days * 4;

  /// Plus grand nombre possible de revenus générés : sur les 7 mois que
  /// touche la période, un salaire et 3 revenus ponctuels au plus par mois.
  static const maxIncomeCount = 7 * 4;

  /// Salaire mensuel de démo, en XOF.
  static const salary = 250000;

  /// Nombre de dépenses par jour, tiré dans cette liste (moyenne ≈ 1,9).
  static const _perDay = [0, 1, 1, 2, 2, 2, 3, 4];

  /// Catégorie → (montant minimal, maximal) en XOF.
  static const _ranges = {
    'food': (300, 8000),
    'transport': (200, 3000),
    'housing': (25000, 50000),
    'utilities': (3000, 20000),
    'phone_internet': (500, 10000),
    'health': (1000, 25000),
    'education': (2000, 30000),
    'shopping': (1000, 40000),
    'leisure': (500, 15000),
    'family_gifts': (1000, 20000),
    'other_expense': (100, 5000),
  };

  static const _notes = [
    'Marché',
    'Taxi moto',
    'Recharge',
    'Pharmacie',
    'Boutique du quartier',
    'Restaurant',
    'Carburant',
    'Cadeau',
  ];

  /// ID déterministe de la dépense de démo numéro [n].
  static String idOf(int n) => appUuid('demo:$n');

  /// ID déterministe du revenu de démo numéro [n].
  static String incomeIdOf(int n) => appUuid('demo-income:$n');

  /// Ajoute les dépenses et revenus de démo des 6 derniers mois ; renvoie
  /// le nombre de lignes réellement ajoutées (0 si elles existent déjà).
  Future<int> generate() async {
    final random = Random(_seed);
    final today = LocalDate.fromDateTime(_now());
    final deviceId = await _db.deviceId();
    final keys = _ranges.keys.toList();
    final rows = <TransactionsCompanion>[];

    for (var offset = 0; offset < _days; offset++) {
      final day = DateTime(today.year, today.month, today.day - offset);
      final count = _perDay[random.nextInt(_perDay.length)];
      for (var i = 0; i < count; i++) {
        final key = keys[random.nextInt(keys.length)];
        final (min, max) = _ranges[key]!;
        // Montant arrondi à 25 F, comme en espèces.
        final amount = (min + random.nextInt(max - min + 1)) ~/ 25 * 25;
        final hasNote = random.nextInt(3) == 0;
        final note = _notes[random.nextInt(_notes.length)];
        final n = rows.length;
        rows.add(
          TransactionsCompanion.insert(
            id: idOf(n),
            updatedAt: DateTime.utc(
              day.year,
              day.month,
              day.day,
              12,
            ).add(Duration(seconds: n)),
            deviceId: deviceId,
            type: TransactionType.expense,
            amountMinor: amount,
            currency: defaultCurrency.code,
            date: LocalDate.fromDateTime(day),
            categoryId: defaultCategoryId(key),
            note: Value(hasNote ? note : null),
          ),
        );
      }
    }

    rows.addAll(_incomes(today, deviceId));

    final before = await _count();
    await _db.batch(
      (batch) => batch.insertAll(
        _db.transactions,
        rows,
        mode: InsertMode.insertOrIgnore,
      ),
    );
    return await _count() - before;
  }

  /// Revenus de démo : un salaire par mois (le 28, ou la veille si c'est un
  /// dimanche) et 0 à 3 revenus ponctuels. Tirage séparé de celui des
  /// dépenses, qui reste ainsi identique à celui de la phase 1.3.
  List<TransactionsCompanion> _incomes(LocalDate today, String deviceId) {
    final random = Random(_seed + 1);
    final first = LocalDate.fromDateTime(
      DateTime(today.year, today.month, today.day - (_days - 1)),
    );
    bool inRange(LocalDate date) =>
        !date.isBefore(first) && !date.isAfter(today);
    final rows = <TransactionsCompanion>[];

    void add(LocalDate date, String key, int amount) {
      final n = rows.length;
      rows.add(
        TransactionsCompanion.insert(
          id: incomeIdOf(n),
          updatedAt: DateTime.utc(
            date.year,
            date.month,
            date.day,
            9,
          ).add(Duration(seconds: n)),
          deviceId: deviceId,
          type: TransactionType.income,
          amountMinor: amount,
          currency: defaultCurrency.code,
          date: date,
          categoryId: defaultCategoryId(key),
        ),
      );
    }

    for (var offset = 0; offset < 7; offset++) {
      final month = DateTime(today.year, today.month - offset);
      final payday = DateTime(month.year, month.month, 28);
      final salaryDay = LocalDate.fromDateTime(
        payday.weekday == DateTime.sunday
            ? payday.subtract(const Duration(days: 1))
            : payday,
      );
      if (inRange(salaryDay)) add(salaryDay, 'salary', salary);

      final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
      final extras = random.nextInt(4);
      for (var i = 0; i < extras; i++) {
        final day = LocalDate(
          month.year,
          month.month,
          1 + random.nextInt(daysInMonth),
        );
        final key = random.nextBool() ? 'business' : 'gift_received';
        final amount = (5000 + random.nextInt(70001)) ~/ 25 * 25;
        if (inRange(day)) add(day, key, amount);
      }
    }
    return rows;
  }

  /// Supprime définitivement les transactions de démo, et elles seules ;
  /// renvoie le nombre de lignes supprimées.
  Future<int> delete() async {
    final ids = [
      for (var n = 0; n < maxCount; n++) idOf(n),
      for (var n = 0; n < maxIncomeCount; n++) incomeIdOf(n),
    ];
    return _db.transaction(() async {
      var deleted = 0;
      // Par paquets, sous la limite de variables de SQLite.
      for (var start = 0; start < ids.length; start += 500) {
        final chunk = ids.sublist(start, min(start + 500, ids.length));
        deleted += await (_db.delete(
          _db.transactions,
        )..where((t) => t.id.isIn(chunk))).go();
      }
      return deleted;
    });
  }

  Future<int> _count() async {
    final count = _db.transactions.id.count();
    final row = await (_db.selectOnly(
      _db.transactions,
    )..addColumns([count])).getSingle();
    return row.read(count)!;
  }
}

final demoDataServiceProvider = Provider<DemoDataService>(
  (ref) =>
      DemoDataService(ref.watch(appDatabaseProvider), ref.watch(clockProvider)),
);
