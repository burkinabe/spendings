import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../transactions/domain/transaction.dart' show maxAmountMinorUnits;

/// Sens d'une dette : ce que je dois, ou ce qu'on me doit (créance).
///
/// Stocké en texte `i_owe` / `owed_to_me` (voir [sqlName]) : ne pas changer
/// ces valeurs.
enum DebtDirection {
  iOwe('i_owe'),
  owedToMe('owed_to_me');

  const DebtDirection(this.sqlName);

  final String sqlName;

  static DebtDirection fromSql(String value) =>
      values.firstWhere((d) => d.sqlName == value);
}

/// Une dette ou une créance envers une personne.
final class Debt {
  Debt({
    required this.id,
    required this.direction,
    required this.personId,
    required this.amount,
    required this.date,
    this.dueDate,
    this.note,
  }) {
    if (!amount.isPositive || amount.minorUnits > maxAmountMinorUnits) {
      throw ArgumentError.value(
        amount.minorUnits,
        'amount',
        'Le montant doit être positif et au plus $maxAmountMinorUnits',
      );
    }
    if (dueDate case final due? when due.isBefore(date)) {
      throw ArgumentError.value(
        due.toIso(),
        'dueDate',
        "L'échéance doit être le même jour ou après la date",
      );
    }
  }

  final String id;
  final DebtDirection direction;
  final String personId;

  /// Montant initial, toujours positif : le sens vient de [direction].
  final Money amount;

  final LocalDate date;

  /// Échéance facultative, le jour même ou après [date] (D7 de la phase 2.2).
  final LocalDate? dueDate;

  final String? note;

  /// Montant signé pour l'affichage : positif pour « on me doit ».
  Money get signedAmount =>
      direction == DebtDirection.owedToMe ? amount : -amount;
}
