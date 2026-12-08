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
import '../../debts/data/debt_repository.dart';
import '../../debts/domain/debt.dart';
import '../../search/presentation/search_screen.dart';
import '../../settings/data/settings_repository.dart';
import '../../transactions/data/transaction_list.dart';
import '../../transactions/domain/transaction.dart';
import '../../transactions/domain/transaction_filter.dart';
import '../../transactions/domain/transaction_summary.dart';
import '../../transactions/presentation/amount_format.dart';
import '../../transactions/presentation/transaction_filters.dart';
import '../data/category_breakdown.dart';
import '../data/debt_summary.dart';
import '../data/month_summary.dart';
import 'category_chart_card.dart';
import 'chart_currency_selector.dart';
import 'monthly_trend_card.dart';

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

    // Graphique du mois, entre le résumé et les dettes (D1 de la phase 3.3).
    final chart = CategoryChartSection(
      onSliceTap: (slice) => _openCategories(context, ref, month, slice),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navDashboard),
        actions: const [SearchButton()],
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
        // Aucune transaction dans l'application (D6 de 3.1), en carte pour
        // laisser la place aux dettes (D5 de 3.2).
        (AsyncData(value: false), _) => _DashboardList(chart: chart, [
          _EmptyCard(
            key: const Key('dashboardFirstExpense'),
            icon: Icons.savings_outlined,
            message: l10n.dashboardFirstExpense,
            action: FilledButton.icon(
              onPressed: () => context.push(AppRoutes.newTransaction),
              icon: const Icon(Icons.add),
              label: Text(l10n.dashboardAddExpense),
            ),
          ),
        ]),
        // Aucune transaction ce mois-ci (D6 de 3.1).
        (_, AsyncData(value: [])) => _DashboardList(chart: chart, [
          _EmptyCard(
            key: const Key('dashboardEmptyMonth'),
            icon: Icons.event_busy_outlined,
            message: l10n.dashboardNoTransactions(monthLabel),
          ),
        ]),
        (_, AsyncData(:final value)) => _DashboardList(chart: chart, [
          for (final summary in orderSummaries(value, defaultCurrency))
            MonthSummaryCard(
              summary,
              // Code de devise seulement s'il y a plusieurs cartes (D3).
              showCurrency: value.length > 1,
              semanticLabel: l10n.dashboardShowTransactions(monthLabel),
              onTap: () => _openTransactions(context, ref, month),
            ),
        ]),
        (_, AsyncError()) => Center(child: Text(l10n.transactionsLoadError)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  /// Onglet Transactions filtré sur [month], les dépenses et les catégories
  /// de [slice] (D7 de la phase 3.3).
  void _openCategories(
    BuildContext context,
    WidgetRef ref,
    YearMonth month,
    BreakdownSlice slice,
  ) {
    ref.read(transactionFilterProvider.notifier)
      ..clear()
      ..setMonth(month)
      ..setType(TransactionType.expense, const [])
      ..setCategories(slice.categoryIds);
    context.go(AppRoutes.transactions);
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
            spacing: 12,
            children: [
              Text(label, style: theme.textTheme.bodyLarge),
              // Montant réduit seulement s'il ne tient pas (écran étroit,
              // très grand montant ; test à 360 dp de la phase 3.3).
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      formatSigned(amount, locale),
                      key: key,
                      style: (style ?? theme.textTheme.bodyLarge)?.copyWith(
                        color: colorOf(amount),
                      ),
                    ),
                  ),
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

/// Liste de l'Accueil : [top] (résumé du mois ou état vide), puis la carte
/// des dettes (D1 et D5 de la phase 3.2).
class _DashboardList extends StatelessWidget {
  const _DashboardList(this.top, {required this.chart});

  final List<Widget> top;

  /// Graphique par catégorie (phase 3.3), entre [top] et les dettes.
  final Widget chart;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
    // Évolution sous le graphique, au-dessus des dettes (D1 de la phase
    // 3.4).
    children: [
      ...top,
      const ChartCurrencySelector(),
      chart,
      const MonthlyTrendSection(),
      const DebtSummarySection(),
    ],
  );
}

/// État vide de l'Accueil en carte, au-dessus des dettes (D5 de la phase
/// 3.2).
class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.message,
    this.action,
    super.key,
  });

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: EmptyState(icon: icon, message: message, action: action),
  );
}

/// Carte des dettes ouvertes, masquée sans dette ouverte, pendant le
/// chargement ou en erreur (D5 et D6 de la phase 3.2).
class DebtSummarySection extends ConsumerWidget {
  const DebtSummarySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(debtSummaryProvider)) {
      AsyncData(:final value) when !value.isEmpty => DebtSummaryCard(
        value,
        onTap: (direction) {
          // Sous-onglet du sens touché, puis onglet Dettes (D4).
          ref.read(debtTabProvider.notifier).select(direction);
          context.go(AppRoutes.debts);
        },
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

/// Résumé des dettes ouvertes : « Je dois » et « On me doit », reste par
/// devise et nombre en retard (D2 de la phase 3.2).
class DebtSummaryCard extends StatelessWidget {
  const DebtSummaryCard(this.summary, {required this.onTap, super.key});

  final DebtSummary summary;
  final ValueChanged<DebtDirection> onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Card(
      key: const Key('debtSummary'),
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              l10n.dashboardDebtsTitle,
              style: theme.textTheme.titleMedium,
            ),
          ),
          for (final direction in DebtDirection.values)
            _DebtSideRow(
              direction: direction,
              side: summary.side(direction),
              onTap: () => onTap(direction),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _DebtSideRow extends StatelessWidget {
  const _DebtSideRow({
    required this.direction,
    required this.side,
    required this.onTap,
  });

  final DebtDirection direction;
  final DebtSideSummary side;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final iOwe = direction == DebtDirection.iOwe;
    final label = iOwe ? l10n.debtDirectionIOwe : l10n.debtDirectionOwedToMe;
    final name = direction.sqlName;
    final amountStyle = theme.textTheme.titleMedium?.copyWith(
      color: iOwe ? null : AppColors.of(context).income,
    );

    return Semantics(
      button: true,
      label: l10n.dashboardShowDebts(label),
      child: InkWell(
        key: Key('debtSide:$name'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: theme.textTheme.bodyLarge),
                    // Retards en rouge (D2, texte de la phase 2.5).
                    if (side.overdue > 0)
                      Text(
                        l10n.debtsOverdueCount(side.overdue),
                        key: Key('debtOverdue:$name'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (side.isEmpty)
                    Text(
                      l10n.dashboardDebtsNothing,
                      key: Key('debtNothing:$name'),
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  for (final total in side.totals)
                    Text(
                      formatSigned(iOwe ? -total : total, locale),
                      key: Key('debtTotal:$name:${total.currency.code}'),
                      style: amountStyle,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
