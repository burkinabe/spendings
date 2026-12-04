import 'package:drift/drift.dart';

import '../../features/categories/data/default_categories.dart';
import '../database/app_database.dart';
import 'snapshot.dart';
import 'snapshot_validation.dart';

/// Applique un [Snapshot] à la base locale (étape 6.4).
///
/// Remplace les cinq tables synchronisées, tombstones comprises ; ne touche
/// jamais `sms_imports` ni `app_meta` (D2). Le snapshot est contrôlé en
/// entier avant la première écriture, puis écrit en une seule transaction :
/// tout ou rien (D3).
class SnapshotRestorer {
  SnapshotRestorer(this._db);

  final AppDatabase _db;

  /// L'appareil contient-il des données saisies (D7) ? Des catégories par
  /// défaut intactes ne comptent pas.
  Future<bool> hasUserData() async {
    final peopleCount = await _count(_db.people);
    final transactionCount = await _count(_db.transactions);
    final debtCount = await _count(_db.debts);
    final repaymentCount = await _count(_db.repayments);
    if (peopleCount + transactionCount + debtCount + repaymentCount > 0) {
      return true;
    }
    final custom = await (_db.select(
      _db.categories,
    )..where((t) => t.deviceId.equals(seedDeviceId).not())).get();
    return custom.isNotEmpty;
  }

  Future<int> _count(ResultSetImplementation<Table, Object?> table) async {
    final total = countAll();
    final row = await (_db.selectOnly(table)..addColumns([total])).getSingle();
    return row.read(total) ?? 0;
  }

  /// Remplace les données synchronisées par [snapshot].
  ///
  /// Lève `SnapshotException(invalid)` si le snapshot est incohérent (rien
  /// n'est écrit) ; toute autre erreur annule la transaction et laisse la
  /// base inchangée.
  Future<void> apply(Snapshot snapshot) async {
    snapshot.validate();
    await _db.transaction(() async {
      await _db.delete(_db.categories).go();
      await _db.delete(_db.people).go();
      await _db.delete(_db.transactions).go();
      await _db.delete(_db.debts).go();
      await _db.delete(_db.repayments).go();
      await _db.batch((batch) {
        batch
          ..insertAll(_db.categories, snapshot.categories)
          ..insertAll(_db.people, snapshot.people)
          ..insertAll(_db.transactions, snapshot.transactions)
          ..insertAll(_db.debts, snapshot.debts)
          ..insertAll(_db.repayments, snapshot.repayments);
      });
      // Catégories par défaut absentes du snapshot (D4) : insertion sans
      // écrasement, sans recréer celles que l'utilisateur a supprimées
      // (leur ligne tombstone vient d'être restaurée).
      await _db.seedDefaultCategories();
    });
  }
}
