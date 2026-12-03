import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../database/app_database.dart';
import '../database/database_providers.dart';
import 'snapshot.dart';

/// Produit un [Snapshot] de la base locale (étape 6.2).
///
/// Lit les cinq tables synchronisées, tombstones comprises, en **une seule
/// transaction** pour ne jamais mélanger deux états (D4). `sms_imports` et
/// `app_meta` ne sont jamais lus (D1). Ne touche ni Drive ni les journaux
/// (D6).
class SnapshotExporter {
  SnapshotExporter(this._db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  Future<Snapshot> export() => _db.transaction(() async {
    // Lignes triées par `id` : ordre canonique du snapshot (D3).
    final deviceId = await _db.deviceId();
    final categories = await (_db.select(
      _db.categories,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    final people = await (_db.select(
      _db.people,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    final transactions = await (_db.select(
      _db.transactions,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    final debts = await (_db.select(
      _db.debts,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    final repayments = await (_db.select(
      _db.repayments,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    return Snapshot(
      exportedAt: _now().toUtc(),
      deviceId: deviceId,
      categories: categories,
      people: people,
      transactions: transactions,
      debts: debts,
      repayments: repayments,
    );
  });
}

/// Exporteur du snapshot, sans écran ; utilisé par la sauvegarde (6.3).
final snapshotExporterProvider = Provider<SnapshotExporter>(
  (ref) => SnapshotExporter(
    ref.watch(appDatabaseProvider),
    now: ref.watch(clockProvider),
  ),
);
