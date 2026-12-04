import 'snapshot.dart';
import 'snapshot_exception.dart';

/// Contrôle de cohérence d'un snapshot **avant** toute écriture (D3 de
/// l'étape 6.4).
///
/// Il couvre ce qui rend un snapshot inapplicable ou incohérent : identifiants
/// mal formés ou en double, références cassées entre tables, montants et
/// devises invalides, noms hors bornes. La base garde le dernier mot : ses
/// propres contraintes annulent la transaction pour tout défaut non listé
/// ici.
extension SnapshotValidation on Snapshot {
  /// Lève `SnapshotException(invalid)` au premier défaut ; ne dit jamais
  /// lequel ni sur quelle ligne (le contenu est personnel).
  void validate() {
    _check(deviceId.isNotEmpty);

    final categoryIds = _uniqueIds(categories.map((r) => r.id));
    final personIds = _uniqueIds(people.map((r) => r.id));
    final debtIds = _uniqueIds(debts.map((r) => r.id));
    _uniqueIds(transactions.map((r) => r.id));
    _uniqueIds(repayments.map((r) => r.id));

    final keys = categories.map((r) => r.key).whereType<String>().toList();
    _check(keys.toSet().length == keys.length);
    for (final row in categories) {
      _check(row.deviceId.isNotEmpty && row.icon.isNotEmpty);
      _check(_length(row.name, 1, 50));
    }

    for (final row in people) {
      _check(row.deviceId.isNotEmpty);
      _check(row.name.isNotEmpty && row.name.length <= 50);
      _check(row.phone == null || row.phone!.length <= 30);
    }

    for (final row in transactions) {
      _check(row.deviceId.isNotEmpty);
      _check(row.amountMinor > 0 && row.currency.length == 3);
      _check(categoryIds.contains(row.categoryId));
    }

    for (final row in debts) {
      _check(row.deviceId.isNotEmpty);
      _check(row.amountMinor > 0 && row.currency.length == 3);
      _check(personIds.contains(row.personId));
    }

    for (final row in repayments) {
      _check(row.deviceId.isNotEmpty);
      _check(row.amountMinor > 0 && row.currency.length == 3);
      _check(debtIds.contains(row.debtId));
    }
  }

  static bool _length(String? value, int min, int max) =>
      value == null || (value.length >= min && value.length <= max);

  static Set<String> _uniqueIds(Iterable<String> ids) {
    final list = ids.toList();
    final set = list.toSet();
    _check(set.length == list.length && set.every((id) => id.length == 36));
    return set;
  }

  static void _check(bool condition) {
    if (!condition) throw const SnapshotException(SnapshotFailure.invalid);
  }
}
