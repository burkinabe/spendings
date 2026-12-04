import 'snapshot.dart';
import 'snapshot_validation.dart';

/// Fusion de deux snapshots (étape 6.5, D1, D4 et D5).
///
/// Chaque table est fusionnée par [mergeRows]. Le résultat porte l'`exportedAt`
/// et le `deviceId` du snapshot [local] : c'est l'appareil courant qui produit
/// le fichier fusionné. Aucune cascade : les lignes supprimées restent
/// présentes (tombstones), donc les références restent résolues.
///
/// Le résultat est contrôlé par `validate()` ; une incohérence lève
/// `SnapshotException(invalid)`, sans dire laquelle (le contenu est personnel).
/// Les deux entrées ne sont pas modifiées.
Snapshot mergeSnapshots(Snapshot local, Snapshot remote) {
  final merged = Snapshot(
    exportedAt: local.exportedAt,
    deviceId: local.deviceId,
    categories: mergeRows(
      local.categories,
      remote.categories,
      id: (r) => r.id,
      updatedAt: (r) => r.updatedAt,
      deviceId: (r) => r.deviceId,
    ),
    people: mergeRows(
      local.people,
      remote.people,
      id: (r) => r.id,
      updatedAt: (r) => r.updatedAt,
      deviceId: (r) => r.deviceId,
    ),
    transactions: mergeRows(
      local.transactions,
      remote.transactions,
      id: (r) => r.id,
      updatedAt: (r) => r.updatedAt,
      deviceId: (r) => r.deviceId,
    ),
    debts: mergeRows(
      local.debts,
      remote.debts,
      id: (r) => r.id,
      updatedAt: (r) => r.updatedAt,
      deviceId: (r) => r.deviceId,
    ),
    repayments: mergeRows(
      local.repayments,
      remote.repayments,
      id: (r) => r.id,
      updatedAt: (r) => r.updatedAt,
      deviceId: (r) => r.deviceId,
    ),
  );
  merged.validate();
  return merged;
}

/// Fusion de deux jeux de lignes d'une même table (étape 6.5, D2 et D3).
///
/// Union par `id` : une ligne présente d'un seul côté est reprise telle
/// quelle ; présente des deux côtés, la plus récente (`updatedAt`) gagne
/// **en entier**. À `updatedAt` égal, le `deviceId` le plus grand gagne ; à
/// égalité totale, la ligne [local] est gardée. Une suppression (tombstone)
/// est une modification comme une autre : elle n'a pas de traitement à part.
///
/// Fonction pure : les listes passées ne sont pas modifiées. Le résultat est
/// trié par `id`, donc identique quel que soit l'ordre des entrées.
///
/// Ne journalise rien et ne renvoie aucun contenu de ligne dans ses erreurs
/// (D6).
List<T> mergeRows<T>(
  List<T> local,
  List<T> remote, {
  required String Function(T row) id,
  required DateTime Function(T row) updatedAt,
  required String Function(T row) deviceId,
}) {
  final merged = <String, T>{for (final row in local) id(row): row};

  for (final candidate in remote) {
    final current = merged[id(candidate)];
    if (current == null ||
        _wins(
          candidate,
          over: current,
          updatedAt: updatedAt,
          deviceId: deviceId,
        )) {
      merged[id(candidate)] = candidate;
    }
  }

  return [for (final key in merged.keys.toList()..sort()) merged[key] as T];
}

/// `true` si [candidate] doit remplacer [current] (D3).
bool _wins<T>(
  T candidate, {
  required T over,
  required DateTime Function(T row) updatedAt,
  required String Function(T row) deviceId,
}) {
  final byDate = updatedAt(candidate).compareTo(updatedAt(over));
  if (byDate != 0) return byDate > 0;
  return deviceId(candidate).compareTo(deviceId(over)) > 0;
}
