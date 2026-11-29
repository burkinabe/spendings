import '../../../core/money/money.dart';

/// Montant signé pour l'affichage : `−2 500 F CFA`, `+10 000 F CFA`, `0 F CFA`.
String formatSigned(Money amount, String locale) {
  final text = amount.abs().format(locale);
  if (amount.isNegative) return '−$text';
  if (amount.isPositive) return '+$text';
  return text;
}
