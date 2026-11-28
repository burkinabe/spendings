import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/format/date_format.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/empty_state.dart';
import '../../categories/presentation/category_icons.dart';
import '../data/transaction_repository.dart';

class TransactionsScreen extends ConsumerWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final transactions = ref.watch(recentTransactionsProvider);
    // Messager propre à l'onglet : ses messages s'affichent dans ce Scaffold,
    // qui remonte le bouton « + » au lieu de le recouvrir.
    return ScaffoldMessenger(
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.navTransactions)),
        floatingActionButton: Builder(
          builder: (context) => FloatingActionButton(
            tooltip: l10n.transactionsAddExpense,
            onPressed: () => _addExpense(context),
            child: const Icon(Icons.add),
          ),
        ),
        body: switch (transactions) {
          AsyncData(:final value) when value.isEmpty => EmptyState(
            icon: Icons.receipt_long_outlined,
            message: l10n.transactionsEmpty,
          ),
          AsyncData(:final value) => _RecentTransactionsList(value),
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

  Future<void> _addExpense(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final savedMessage = context.l10n.addExpenseSaved;
    final saved = await context.push<bool>(AppRoutes.newExpense);
    if (saved ?? false) {
      messenger.showSnackBar(SnackBar(content: Text(savedMessage)));
    }
  }
}

// Provisoire : remplacé en 1.3 par la liste groupée par jour.
class _RecentTransactionsList extends StatelessWidget {
  const _RecentTransactionsList(this.items);

  final List<TransactionWithCategory> items;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    return ListView.builder(
      // Laisse la place au bouton « + » sous la dernière ligne.
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final (:transaction, :category) = items[index];
        final date = AppDateFormat.day(context, transaction.date.toDateTime());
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
          title: Text(category?.displayName(context.l10n) ?? ''),
          subtitle: Text(
            [date, ?transaction.note].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Text(
            '−${transaction.amount.format(locale)}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        );
      },
    );
  }
}
