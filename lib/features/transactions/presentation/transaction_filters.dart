import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/format/date_format.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../categories/data/category_repository.dart';
import '../../categories/domain/category.dart';
import '../../categories/presentation/category_icons.dart';
import '../data/transaction_list.dart';
import '../domain/transaction.dart';
import '../domain/transaction_filter.dart';
import '../domain/transaction_summary.dart';
import 'amount_format.dart';

/// Toutes les catégories connues (dépenses puis revenus), vide pendant le
/// chargement.
List<Category> _allCategories(WidgetRef ref) => [
  ...?ref.watch(categoriesByTypeProvider(CategoryType.expense)).value,
  ...?ref.watch(categoriesByTypeProvider(CategoryType.income)).value,
];

/// Puces de filtre (Mois, Type, Catégories, Effacer), et barre du mois
/// quand il est choisi (D5–D8 de la phase 1.6).
class TransactionFilterBar extends ConsumerWidget {
  const TransactionFilterBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final filter = ref.watch(transactionFilterProvider);
    final notifier = ref.read(transactionFilterProvider.notifier);
    final categories = _allCategories(ref);
    final thisMonth = YearMonth.of(
      LocalDate.fromDateTime(ref.watch(clockProvider)()),
    );
    final month = filter.month;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            spacing: 8,
            children: [
              FilterChip(
                key: const Key('monthFilter'),
                label: Text(l10n.filtersMonth),
                selected: month != null,
                onSelected: (selected) =>
                    notifier.setMonth(selected ? thisMonth : null),
              ),
              _TypeChip(
                type: filter.type,
                onChanged: (type) => notifier.setType(type, categories),
              ),
              FilterChip(
                key: const Key('categoryFilter'),
                label: Text(_categoriesLabel(context, filter, categories)),
                selected: filter.categoryIds.isNotEmpty,
                onSelected: (_) => _openCategories(context, ref, filter),
              ),
              if (filter.isActive)
                ActionChip(
                  key: const Key('clearFilters'),
                  avatar: const Icon(Icons.close, size: 18),
                  label: Text(l10n.filtersClear),
                  onPressed: notifier.clear,
                ),
            ],
          ),
        ),
        if (month != null)
          MonthBar(
            month: month,
            canGoNext: month.isBefore(thisMonth),
            onChanged: notifier.setMonth,
          ),
      ],
    );
  }

  String _categoriesLabel(
    BuildContext context,
    TransactionFilter filter,
    List<Category> categories,
  ) {
    final l10n = context.l10n;
    final ids = filter.categoryIds;
    if (ids.isEmpty) return l10n.filtersCategories;
    if (ids.length == 1) {
      for (final category in categories) {
        if (category.id == ids.single) return category.displayName(l10n);
      }
    }
    return l10n.filtersCategoriesCount(ids.length);
  }

  Future<void> _openCategories(
    BuildContext context,
    WidgetRef ref,
    TransactionFilter filter,
  ) async {
    final selected = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) =>
          _CategorySheet(type: filter.type, initial: filter.categoryIds),
    );
    if (selected != null) {
      ref.read(transactionFilterProvider.notifier).setCategories(selected);
    }
  }
}

/// Puce Type : menu Tout / Dépenses / Revenus (D6).
class _TypeChip extends StatelessWidget {
  const _TypeChip({required this.type, required this.onChanged});

  final TransactionType? type;
  final ValueChanged<TransactionType?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String label(TransactionType? type) => switch (type) {
      null => l10n.filtersTypeAll,
      TransactionType.expense => l10n.filtersTypeExpenses,
      TransactionType.income => l10n.filtersTypeIncome,
    };
    return MenuAnchor(
      menuChildren: [
        for (final choice in [
          null,
          TransactionType.expense,
          TransactionType.income,
        ])
          MenuItemButton(
            leadingIcon: Icon(choice == type ? Icons.check : null, size: 18),
            onPressed: () => onChanged(choice),
            child: Text(label(choice)),
          ),
      ],
      builder: (context, controller, _) => FilterChip(
        key: const Key('typeFilter'),
        label: Text(type == null ? l10n.filtersType : label(type)),
        selected: type != null,
        onSelected: (_) =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}

/// Barre « ‹ novembre 2026 › » ; › inactive sur le mois en cours (D5).
/// Partagée par le filtre des transactions et l'Accueil (D1 de la phase
/// 3.1).
class MonthBar extends StatelessWidget {
  const MonthBar({
    required this.month,
    required this.canGoNext,
    required this.onChanged,
    super.key,
  });

  final YearMonth month;
  final bool canGoNext;
  final ValueChanged<YearMonth> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          IconButton(
            tooltip: l10n.filtersPreviousMonth,
            onPressed: () => onChanged(month.previous),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Text(
              AppDateFormat.month(context, month.firstDay.toDateTime()),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            tooltip: l10n.filtersNextMonth,
            onPressed: canGoNext ? () => onChanged(month.next) : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}

/// Feuille du choix des catégories (D7) ; renvoie le choix à appliquer.
class _CategorySheet extends ConsumerStatefulWidget {
  const _CategorySheet({required this.type, required this.initial});

  final TransactionType? type;
  final Set<String> initial;

  @override
  ConsumerState<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends ConsumerState<_CategorySheet> {
  late final Set<String> _selected = {...widget.initial};

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final sections = [
      if (widget.type != TransactionType.income)
        (l10n.categoriesExpenses, CategoryType.expense),
      if (widget.type != TransactionType.expense)
        (l10n.categoriesIncome, CategoryType.income),
    ];
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final (title, type) in sections) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                    for (final category
                        in ref.watch(categoriesByTypeProvider(type)).value ??
                            const <Category>[])
                      CheckboxListTile(
                        value: _selected.contains(category.id),
                        onChanged: (checked) => setState(() {
                          if (checked ?? false) {
                            _selected.add(category.id);
                          } else {
                            _selected.remove(category.id);
                          }
                        }),
                        secondary: CircleAvatar(
                          backgroundColor: Color(category.color),
                          foregroundColor: Colors.white,
                          child: Icon(
                            CategoryIcons.resolve(category.icon),
                            size: 20,
                          ),
                        ),
                        title: Text(category.displayName(l10n)),
                      ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                children: [
                  TextButton(
                    onPressed: () => setState(_selected.clear),
                    child: Text(l10n.filtersClearAll),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(_selected),
                    child: Text(l10n.filtersApply),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Total de la sélection : revenus, dépenses, solde par devise (D9).
class SelectionSummaryCard extends ConsumerWidget {
  const SelectionSummaryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(transactionSummaryProvider).value;
    if (summary == null || summary.isEmpty) return const SizedBox.shrink();
    return Card(
      key: const Key('selectionSummary'),
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Column(
          spacing: 12,
          children: [for (final entry in summary) _SummaryRow(entry)],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(this.summary);

  final CurrencySummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final green = AppColors.of(context).income;

    Widget cell(String label, Money amount, {bool bold = false}) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelMedium),
          const SizedBox(height: 2),
          Text(
            formatSigned(amount, locale),
            style:
                (bold ? theme.textTheme.titleMedium : theme.textTheme.bodyLarge)
                    ?.copyWith(color: amount.isPositive ? green : null),
          ),
        ],
      ),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        cell(l10n.summaryIncome, summary.income),
        cell(l10n.summaryExpense, -summary.expense),
        cell(l10n.summaryBalance, summary.balance, bold: true),
      ],
    );
  }
}
