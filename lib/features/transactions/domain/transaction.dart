import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../categories/domain/category.dart';

/// Sens d'une transaction.
///
/// Stocké en texte (`expense` / `income`) : ne pas renommer les valeurs.
enum TransactionType { expense, income }

/// Origine d'une transaction.
///
/// Stockée en texte (`manual` / `sms`) : ne pas renommer les valeurs.
enum TransactionSource { manual, sms }

/// Devise des données de démo (D10 de la phase 1.8). Les saisies utilisent
/// le réglage `defaultCurrencyProvider`.
const defaultCurrency = Currency.xof;

/// Montant maximal accepté, en unités mineures.
const maxAmountMinorUnits = 999999999999;

/// Longueur maximale d'une référence opérateur (D4 de la phase 4.1).
const maxExternalRefLength = 100;

/// Une dépense ou une rentrée d'argent.
final class Transaction {
  Transaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.date,
    required this.categoryId,
    this.note,
    this.source = TransactionSource.manual,
    this.externalRef,
  }) {
    if (!amount.isPositive || amount.minorUnits > maxAmountMinorUnits) {
      throw ArgumentError.value(
        amount.minorUnits,
        'amount',
        'Le montant doit être positif et au plus $maxAmountMinorUnits',
      );
    }
    // Référence opérateur : seulement pour un SMS, non vide, bornée (D4 de
    // la phase 4.1).
    if (externalRef case final ref?) {
      if (source != TransactionSource.sms) {
        throw ArgumentError.value(
          ref,
          'externalRef',
          'Une référence opérateur exige la source sms',
        );
      }
      if (ref.isEmpty ||
          ref.trim() != ref ||
          ref.length > maxExternalRefLength) {
        throw ArgumentError.value(
          ref,
          'externalRef',
          'Référence vide, avec des espaces autour ou de plus de '
              '$maxExternalRefLength caractères',
        );
      }
    }
  }

  final String id;
  final TransactionType type;

  /// Toujours positif : le sens vient de [type].
  final Money amount;

  final LocalDate date;
  final String categoryId;
  final String? note;
  final TransactionSource source;

  /// Référence de l'opérateur Mobile Money, si la transaction vient d'un SMS.
  final String? externalRef;
}

/// Note nettoyée : espaces en trop retirés, vide → `null`.
String? normalizeNote(String? note) {
  final trimmed = note?.trim();
  return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
}

/// Une transaction avec sa catégorie (`null` si introuvable localement).
typedef TransactionWithCategory = ({
  Transaction transaction,
  Category? category,
});
