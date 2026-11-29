import '../../../core/local_date.dart';
import '../../categories/domain/category.dart';
import 'transaction.dart';

/// Un mois civil (année et mois), sans jour.
final class YearMonth implements Comparable<YearMonth> {
  YearMonth(this.year, this.month) {
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', 'Mois entre 1 et 12');
    }
  }

  /// Le mois qui contient [date].
  factory YearMonth.of(LocalDate date) => YearMonth(date.year, date.month);

  final int year;
  final int month;

  LocalDate get firstDay => LocalDate(year, month, 1);

  LocalDate get lastDay =>
      LocalDate.fromDateTime(DateTime.utc(year, month + 1, 0));

  YearMonth get previous =>
      month == 1 ? YearMonth(year - 1, 12) : YearMonth(year, month - 1);

  YearMonth get next =>
      month == 12 ? YearMonth(year + 1, 1) : YearMonth(year, month + 1);

  bool contains(LocalDate date) => date.year == year && date.month == month;

  @override
  int compareTo(YearMonth other) =>
      year != other.year ? year - other.year : month - other.month;

  bool isBefore(YearMonth other) => compareTo(other) < 0;
  bool isAfter(YearMonth other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) =>
      other is YearMonth && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);

  @override
  String toString() => '$year-${month.toString().padLeft(2, '0')}';
}

/// Catégorie de même sens que [type].
CategoryType categoryTypeOf(TransactionType type) => switch (type) {
  TransactionType.expense => CategoryType.expense,
  TransactionType.income => CategoryType.income,
};

/// Filtres de la liste des transactions (D1 de la phase 1.6).
///
/// Sans critère, le filtre est inactif et la liste est complète.
final class TransactionFilter {
  const TransactionFilter({this.month, this.type, this.categoryIds = const {}});

  /// Le filtre inactif.
  static const none = TransactionFilter();

  /// Mois affiché ; `null` = toutes les dates.
  final YearMonth? month;

  /// Type affiché ; `null` = dépenses et revenus.
  final TransactionType? type;

  /// Catégories affichées ; vide = toutes.
  final Set<String> categoryIds;

  bool get isActive => month != null || type != null || categoryIds.isNotEmpty;

  TransactionFilter withMonth(YearMonth? month) =>
      TransactionFilter(month: month, type: type, categoryIds: categoryIds);

  TransactionFilter withCategories(Set<String> categoryIds) =>
      TransactionFilter(month: month, type: type, categoryIds: categoryIds);

  /// Change le type et retire les catégories de l'autre sens, connues par
  /// [categories] (D7 de la phase 1.6). Une catégorie inconnue de
  /// [categories] est retirée aussi quand un type est choisi.
  TransactionFilter withType(
    TransactionType? type,
    Iterable<Category> categories,
  ) {
    if (type == null) {
      return TransactionFilter(month: month, categoryIds: categoryIds);
    }
    final kept = {
      for (final category in categories)
        if (category.type == categoryTypeOf(type) &&
            categoryIds.contains(category.id))
          category.id,
    };
    return TransactionFilter(month: month, type: type, categoryIds: kept);
  }

  /// Vrai si [transaction] passe le filtre.
  bool matches(Transaction transaction) =>
      (month?.contains(transaction.date) ?? true) &&
      (type == null || transaction.type == type) &&
      (categoryIds.isEmpty || categoryIds.contains(transaction.categoryId));

  @override
  bool operator ==(Object other) =>
      other is TransactionFilter &&
      other.month == month &&
      other.type == type &&
      other.categoryIds.length == categoryIds.length &&
      other.categoryIds.containsAll(categoryIds);

  @override
  int get hashCode =>
      Object.hash(month, type, Object.hashAllUnordered(categoryIds));

  @override
  String toString() =>
      'TransactionFilter(month: $month, type: $type, '
      'categories: $categoryIds)';
}
