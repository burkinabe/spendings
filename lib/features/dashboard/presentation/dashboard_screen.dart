import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/format/date_format.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/empty_state.dart';
import '../../settings/data/settings_repository.dart';
import '../../transactions/data/transaction_list.dart';
import '../../transactions/domain/transaction_filter.dart';
import '../../transactions/domain/transaction_summary.dart';
import '../../transactions/presentation/amount_format.dart';
import '../../transactions/presentation/transaction_filters.dart';
import '../data/month_summary.dart';

/// Accueil : résumé du mois choisi, une carte par devise (D1 à D7 de la
/// phase 3.1).
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final month = ref.watch(dashboardMonthProvider);
    final today = LocalDate.fromDateTime(ref.watch(clockProvider)());
    final notifier = ref.read(dashboardMonthProvider.notifier);
    final monthLabel = AppDateFormat.month(
      context,
      month.firstDay.toDateTime(),
    );
    final defaultCurrency =
        ref.watch(defaultCurrencyProvider).value ??
        SettingsRepository.fallbackCurrency;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navDashboard),
        // Sélecteur de mois à la place de la ligne du mois (D1, D7).
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: MonthBar(
            month: month,
            canGoNext: month.isBefore(YearMonth.of(today)),
            onChanged: (target) =>
                target.isBefore(month) ? notifier.previous() : notifier.next(),
          ),
        ),
      ),
      body: switch ((
        ref.watch(hasAnyTransactionProvider),
        ref.watch(monthSummaryProvider),
      )) {
        // Aucune transaction dans l'application (D6).
        (AsyncData(value: false), _) => EmptyState(
          key: const Key('dashboardFirstExpense'),
          icon: Icons.savings_outlined,
          message: l10n.dashboardFirstExpense,
          action: FilledButton.icon(
            onPressed: () => context.push(AppRoutes.newTransaction),
            icon: const Icon(Icons.add),
            label: Text(l10n.dashboardAddExpense),
          ),
        ),
        // Aucune transaction ce mois-ci (D6).
        (_, AsyncData(value: [])) => EmptyState(
          key: const Key('dashboardEmptyMonth'),
          icon: Icons.event_busy_outlined,
          message: l10n.dashboardNoTransactions(monthLabel),
        ),
        (_, AsyncData(:final value)) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            for (final summary in orderSummaries(value, defaultCurrency))
              MonthSummaryCard(
                summary,
                // Code de devise seulement s'il y a plusieurs cartes (D3).
                showCurrency: value.length > 1,
                semanticLabel: l10n.dashboardShowTransactions(monthLabel),
                onTap: () => _openTransactions(context, ref, month),
              ),
          ],
        ),
        (_, AsyncError()) => Center(child: Text(l10n.transactionsLoadError)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  /// Onglet Transactions filtré sur [month] seulement (D5).
  void _openTransactions(BuildContext context, WidgetRef ref, YearMonth month) {
    ref.read(transactionFilterProvider.notifier)
      ..clear()
      ..setMonth(month);
    context.go(AppRoutes.transactions);
  }
}

/// Carte du résumé d'un mois dans une devise : revenus, dépenses, solde en
/// grand (D2 de la phase 3.1).
class MonthSummaryCard extends StatelessWidget {
  const MonthSummaryCard(
    this.summary, {
    required this.showCurrency,
    required this.semanticLabel,
    required this.onTap,
    super.key,
  });

  final CurrencySummary summary;
  final bool showCurrency;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final green = AppColors.of(context).income;
    Color? colorOf(Money amount) => amount.isPositive ? green : null;

    Widget row(String label, Money amount, {TextStyle? style, Key? key}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
              Text(
                formatSigned(amount, locale),
                key: key,
                style: (style ?? theme.textTheme.bodyLarge)?.copyWith(
                  color: colorOf(amount),
                ),
              ),
            ],
          ),
        );

    final code = summary.currency.code;
    return Card(
      key: Key('monthSummary:$code'),
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        label: semanticLabel,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showCurrency) ...[
                  Text(code, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                ],
                row(
                  l10n.summaryIncome,
                  summary.income,
                  key: Key('income:$code'),
                ),
                row(
                  l10n.summaryExpense,
                  -summary.expense,
                  key: Key('expense:$code'),
                ),
                const Divider(height: 24),
                row(
                  l10n.summaryBalance,
                  summary.balance,
                  key: Key('balance:$code'),
                  style: theme.textTheme.headlineSmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
