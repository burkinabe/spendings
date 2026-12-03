import 'package:flutter/foundation.dart';

import '../database/app_database.dart';

/// Version du **format** du snapshot (D2 de l'étape 6.2), indépendante de la
/// version du schéma de la base.
const snapshotFormatVersion = 1;

/// Photographie des données synchronisées (D1) : les cinq tables avec leurs
/// lignes supprimées (tombstones). `sms_imports` et `app_meta` n'en font pas
/// partie.
///
/// Contient des données personnelles : ne jamais le journaliser (D6).
@immutable
final class Snapshot {
  const Snapshot({
    required this.exportedAt,
    required this.deviceId,
    this.categories = const [],
    this.people = const [],
    this.transactions = const [],
    this.debts = const [],
    this.repayments = const [],
  });

  /// Instant de l'export (UTC).
  final DateTime exportedAt;

  /// Appareil qui a produit le snapshot.
  final String deviceId;

  final List<CategoryRow> categories;
  final List<PersonRow> people;
  final List<TransactionRow> transactions;
  final List<DebtRow> debts;
  final List<RepaymentRow> repayments;

  @override
  bool operator ==(Object other) =>
      other is Snapshot &&
      other.exportedAt == exportedAt &&
      other.deviceId == deviceId &&
      listEquals(other.categories, categories) &&
      listEquals(other.people, people) &&
      listEquals(other.transactions, transactions) &&
      listEquals(other.debts, debts) &&
      listEquals(other.repayments, repayments);

  @override
  int get hashCode => Object.hash(
    exportedAt,
    deviceId,
    Object.hashAll(categories),
    Object.hashAll(people),
    Object.hashAll(transactions),
    Object.hashAll(debts),
    Object.hashAll(repayments),
  );

  /// Ne révèle aucune donnée : seulement les effectifs.
  @override
  String toString() =>
      'Snapshot(categories: ${categories.length}, people: ${people.length}, '
      'transactions: ${transactions.length}, debts: ${debts.length}, '
      'repayments: ${repayments.length})';
}
