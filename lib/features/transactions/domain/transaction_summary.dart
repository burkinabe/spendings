import '../../../core/money/money.dart';

/// Total d'une sélection de transactions dans une devise (D9 de la phase
/// 1.6) : revenus et dépenses (positifs), et leur solde.
final class CurrencySummary {
  CurrencySummary({required this.income, required this.expense})
    : assert(income.currency == expense.currency);

  /// Somme des revenus, positive ou nulle.
  final Money income;

  /// Somme des dépenses, positive ou nulle.
  final Money expense;

  Currency get currency => income.currency;

  /// Revenus moins dépenses.
  Money get balance => income - expense;

  @override
  bool operator ==(Object other) =>
      other is CurrencySummary &&
      other.income == income &&
      other.expense == expense;

  @override
  int get hashCode => Object.hash(income, expense);

  @override
  String toString() => 'CurrencySummary(income: $income, expense: $expense)';
}
