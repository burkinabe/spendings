import 'snapshot.dart';
import 'snapshot_validation.dart';

/// Durée de conservation d'un tombstone (règle de `specs/tech-stack.md`).
const tombstoneRetention = Duration(days: 90);

/// Retire d'un [Snapshot] les tombstones de plus de [retention] (étape 6.9,
/// D1 à D3).
///
/// - Seule une ligne supprimée (`deletedAt` renseigné) dont la date est
///   **strictement** antérieure à `now − retention` est candidate ; une ligne
///   active n'est jamais retirée, une date future n'est jamais périmée.
/// - Une candidate n'est retirée que si aucune ligne **conservée** ne la
///   référence : on traite les remboursements, puis les dettes, les
///   transactions, les personnes et les catégories.
/// - Le tombstone d'une catégorie par défaut (`key` non nulle) est toujours
///   conservé, pour qu'elle ne soit pas recréée au démarrage.
///
/// Fonction pure : [snapshot] n'est pas modifié ; `exportedAt` et `deviceId`
/// sont conservés. Le résultat est contrôlé par `validate()`. Ne journalise
/// rien et ne renvoie aucun contenu de ligne dans ses erreurs (D6).
Snapshot purgeTombstones(
  Snapshot snapshot, {
  required DateTime now,
  Duration retention = tombstoneRetention,
}) {
  final cutoff = now.toUtc().subtract(retention);
  bool expired(DateTime? deletedAt) =>
      deletedAt != null && deletedAt.toUtc().isBefore(cutoff);

  final repayments = [
    for (final row in snapshot.repayments)
      if (!expired(row.deletedAt)) row,
  ];
  final debtsReferenced = {for (final row in repayments) row.debtId};

  final debts = [
    for (final row in snapshot.debts)
      if (!expired(row.deletedAt) || debtsReferenced.contains(row.id)) row,
  ];
  final peopleReferenced = {for (final row in debts) row.personId};

  final transactions = [
    for (final row in snapshot.transactions)
      if (!expired(row.deletedAt)) row,
  ];
  final categoriesReferenced = {for (final row in transactions) row.categoryId};

  final people = [
    for (final row in snapshot.people)
      if (!expired(row.deletedAt) || peopleReferenced.contains(row.id)) row,
  ];
  final categories = [
    for (final row in snapshot.categories)
      if (!expired(row.deletedAt) ||
          row.key != null ||
          categoriesReferenced.contains(row.id))
        row,
  ];

  final purged = Snapshot(
    exportedAt: snapshot.exportedAt,
    deviceId: snapshot.deviceId,
    categories: categories,
    people: people,
    transactions: transactions,
    debts: debts,
    repayments: repayments,
  );
  purged.validate();
  return purged;
}
