import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/empty_state.dart';
import '../../categories/presentation/category_icons.dart';
import '../data/transaction_list.dart';
import '../domain/day_group.dart';
import '../domain/transaction.dart';
import 'day_label.dart';

/// Montant signé pour l'affichage : `−2 500 F CFA`, `+10 000 F CFA`, `0 F CFA`.
String formatSigned(Money amount, String locale) {
  final text = amount.abs().format(locale);
  if (amount.isNegative) return '−$text';
  if (amount.isPositive) return '+$text';
  return text;
}

class TransactionsScreen extends ConsumerWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final list = ref.watch(transactionListProvider);
    // Messager propre à l'onglet : ses messages s'affichent dans ce Scaffold,
    // qui remonte le bouton « + » au lieu de le recouvrir.
    return ScaffoldMessenger(
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.navTransactions)),
        floatingActionButton: Builder(
          builder: (context) => FloatingActionButton(
            tooltip: l10n.transactionsAdd,
            onPressed: () => _addTransaction(context),
            child: const Icon(Icons.add),
          ),
        ),
        body: switch (list) {
          AsyncData(:final value) when value.isEmpty => EmptyState(
            icon: Icons.receipt_long_outlined,
            message: l10n.transactionsEmpty,
          ),
          AsyncData(:final value) => _DayGroupList(value),
          AsyncError() => Center(
            child: Text(
              l10n.transactionsLoadError,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }

  Future<void> _addTransaction(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final saved = await context.push<TransactionType>(AppRoutes.newTransaction);
    final message = switch (saved) {
      TransactionType.expense => l10n.transactionFormExpenseSaved,
      TransactionType.income => l10n.transactionFormIncomeSaved,
      null => null,
    };
    if (message != null) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }
}

/// Liste groupée par jour, en-têtes collants, page suivante chargée à
/// l'approche du bas.
class _DayGroupList extends ConsumerWidget {
  const _DayGroupList(this.list);

  final TransactionList list;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = LocalDate.fromDateTime(ref.watch(clockProvider)());
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        final metrics = notification.metrics;
        if (list.hasMore && metrics.extentAfter < metrics.viewportDimension) {
          ref.read(transactionListProvider.notifier).loadMore();
        }
        return false;
      },
      child: CustomScrollView(
        slivers: [
          for (final group in list.groups)
            SliverMainAxisGroup(
              key: ValueKey(group.date),
              slivers: [
                PinnedHeaderSliver(
                  child: _DayHeader(group: group, today: today),
                ),
                SliverList.list(
                  children: [
                    for (final item in group.items) TransactionTile(item),
                  ],
                ),
              ],
            ),
          SliverToBoxAdapter(
            child: Padding(
              // Laisse la place au bouton « + » sous la dernière ligne.
              padding: const EdgeInsets.only(top: 16, bottom: 88),
              child: list.isLoadingMore
                  ? const Center(child: CircularProgressIndicator())
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// En-tête d'un jour : libellé de date et total net du jour.
class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.group, required this.today});

  final DayGroup group;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final style = theme.textTheme.titleSmall?.copyWith(
      color: theme.colorScheme.primary,
    );
    return Material(
      color: theme.colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Semantics(
          header: true,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  dayLabel(
                    group.date,
                    today: today,
                    l10n: context.l10n,
                    locale: locale,
                  ),
                  style: style,
                ),
              ),
              Text.rich(
                TextSpan(
                  children: [
                    for (final (i, total) in group.totals.indexed) ...[
                      if (i > 0) const TextSpan(text: ' · '),
                      TextSpan(
                        text: formatSigned(total, locale),
                        // Total positif en vert, sinon couleur de l'en-tête
                        // (D6 de la phase 1.4).
                        style: total.isPositive
                            ? TextStyle(color: AppColors.of(context).income)
                            : null,
                      ),
                    ],
                  ],
                ),
                style: style,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ligne d'une transaction : catégorie, note, montant signé.
class TransactionTile extends StatelessWidget {
  const TransactionTile(this.item, {super.key});

  final TransactionWithCategory item;

  @override
  Widget build(BuildContext context) {
    final (:transaction, :category) = item;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final note = transaction.note;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: category == null ? null : Color(category.color),
        foregroundColor: Colors.white,
        child: Icon(
          category == null
              ? CategoryIcons.fallback
              : CategoryIcons.resolve(category.icon),
          size: 20,
        ),
      ),
      title: Text(
        category?.displayName(context.l10n) ??
            context.l10n.transactionsUnknownCategory,
      ),
      subtitle: note == null
          ? null
          : Text(note, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Text(
        formatSigned(signedAmount(transaction), locale),
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          // Revenus en vert ; dépenses en couleur de texte (D6 de 1.4).
          color: transaction.type == TransactionType.income
              ? AppColors.of(context).income
              : null,
        ),
      ),
    );
  }
}
