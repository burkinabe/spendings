import '../../../core/local_date.dart';
import '../../../core/money/money.dart';

/// Un remboursement, partiel ou total, d'une dette ou d'une créance.
final class Repayment {
  const Repayment({
    required this.id,
    required this.debtId,
    required this.amount,
    required this.date,
    this.note,
  });

  final String id;
  final String debtId;

  /// Toujours positif, dans la devise de la dette.
  final Money amount;

  final LocalDate date;
  final String? note;
}
