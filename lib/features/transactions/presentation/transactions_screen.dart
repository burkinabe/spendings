import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/local_date.dart';
import '../../../core/widgets/empty_state.dart';
import '../../categories/presentation/category_icons.dart';
import '../../mobile_money/presentation/sms_inbox_screen.dart';
import '../../search/presentation/search_screen.dart';
import '../data/transaction_list.dart';
import '../data/transaction_repository.dart';
import '../domain/day_group.dart';
import '../domain/transaction.dart';
import 'amount_format.dart';
import 'day_label.dart';
import 'sms_badge.dart';
import 'transaction_filters.dart';
import 'transaction_form_screen.dart';

export 'amount_format.dart' show formatSigned;

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  /// Messager propre à l'onglet : ses messages s'affichent dans ce Scaffold,
  /// qui remonte le bouton « + » au lieu de le recouvrir.
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  /// Transactions glissées, masquées sans attendre la réémission de la
  /// liste (D9 de la phase 1.5).
  final _hidden = <String>{};

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final list = ref.watch(transactionListProvider);
    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.navTransactions),
          // Opérations Mobile Money à valider (D1 de la phase 4.5).
          actions: const [SearchButton(), SmsInboxButton()],
        ),
        floatingActionButton: FloatingActionButton(
          tooltip: l10n.transactionsAdd,
          onPressed: () => _open(AppRoutes.newTransaction),
          child: const Icon(Icons.add),
        ),
        body: _body(context, list),
      ),
    );
  }

  Widget _body(BuildContext context, AsyncValue<TransactionList> list) {
    final l10n = context.l10n;
    final filter = ref.watch(transactionFilterProvider);
    final value = list.value;
    // Liste vraiment vide : ni puces ni total, rien à filtrer.
    if (value != null && value.isEmpty && !filter.isActive) {
      return EmptyState(
        icon: Icons.receipt_long_outlined,
        message: l10n.transactionsEmpty,
      );
    }
    final Widget content = switch (list) {
      AsyncData(:final value) when value.isEmpty => _FilteredEmpty(
        onClear: ref.read(transactionFilterProvider.notifier).clear,
      ),
      AsyncData(:final value) => _DayGroupList(
        value,
        hidden: _hidden,
        showSummary: filter.isActive,
        onTap: (id) => _open(AppRoutes.editTransaction(id)),
        onDismissed: _dismiss,
      ),
      AsyncError() => Center(
        child: Text(
          l10n.transactionsLoadError,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
    return Column(
      children: [
        const TransactionFilterBar(),
        Expanded(child: content),
      ],
    );
  }

  /// Ouvre le formulaire à [location], puis affiche le message de son
  /// résultat (D10 de la phase 1.5).
  Future<void> _open(String location) async {
    final result = await context.push<TransactionFormResult>(location);
    if (!mounted) return;
    final l10n = context.l10n;
    switch (result) {
      case TransactionAdded(type: TransactionType.expense):
        _show(l10n.transactionFormExpenseSaved);
      case TransactionAdded(type: TransactionType.income):
        _show(l10n.transactionFormIncomeSaved);
      case TransactionUpdated():
        _show(l10n.transactionFormUpdated);
      case TransactionDeleted(:final id):
        _showDeleted(id);
      case TransactionGone():
        _show(l10n.transactionsGone);
      case null:
        break;
    }
  }

  Future<void> _dismiss(String id) async {
    setState(() => _hidden.add(id));
    final deleted = await ref.read(transactionRepositoryProvider).delete(id);
    if (!mounted) return;
    if (deleted) {
      _showDeleted(id);
    } else {
      _show(context.l10n.transactionsGone);
    }
  }

  void _show(String message) {
    _messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// « Transaction supprimée » avec « Annuler », pendant 5 secondes ; une
  /// nouvelle suppression remplace le message (D8 de la phase 1.5).
  void _showDeleted(String id) {
    final l10n = context.l10n;
    _messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.transactionsDeleted),
          duration: const Duration(seconds: 5),
          // Avec une action, un message reste affiché par défaut.
          persist: false,
          action: SnackBarAction(
            label: l10n.transactionsUndo,
            onPressed: () => _undo(id),
          ),
        ),
      );
  }

  Future<void> _undo(String id) async {
    await ref.read(transactionRepositoryProvider).restore(id);
    if (mounted) setState(() => _hidden.remove(id));
  }
}

/// Liste groupée par jour, en-têtes collants, page suivante chargée à
/// l'approche du bas.
class _DayGroupList extends ConsumerWidget {
  const _DayGroupList(
    this.list, {
    required this.hidden,
    required this.showSummary,
    required this.onTap,
    required this.onDismissed,
  });

  final TransactionList list;

  /// Transactions à ne pas afficher (glissées, en cours de suppression).
  final Set<String> hidden;

  /// Affiche le total de la sélection en tête (filtre actif, D9 de 1.6).
  final bool showSummary;

  final ValueChanged<String> onTap;
  final ValueChanged<String> onDismissed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = LocalDate.fromDateTime(ref.watch(clockProvider)());
    final groups = [
      for (final group in list.groups)
        if (group.items.any((i) => !hidden.contains(i.transaction.id)))
          DayGroup(
            date: group.date,
            totals: group.totals,
            items: [
              for (final item in group.items)
                if (!hidden.contains(item.transaction.id)) item,
            ],
          ),
    ];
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
          if (showSummary)
            const SliverToBoxAdapter(child: SelectionSummaryCard()),
          for (final group in groups)
            SliverMainAxisGroup(
              key: ValueKey(group.date),
              slivers: [
                PinnedHeaderSliver(
                  child: _DayHeader(group: group, today: today),
                ),
                SliverList.list(
                  children: [
                    for (final item in group.items)
                      _DismissibleTile(
                        item,
                        onTap: () => onTap(item.transaction.id),
                        onDismissed: () => onDismissed(item.transaction.id),
                      ),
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

/// Ligne qu'on glisse vers la gauche pour la supprimer (D7 de la phase 1.5).
class _DismissibleTile extends StatelessWidget {
  const _DismissibleTile(
    this.item, {
    required this.onTap,
    required this.onDismissed,
  });

  final TransactionWithCategory item;
  final VoidCallback onTap;
  final VoidCallback onDismissed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey(item.transaction.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDismissed(),
      background: ColoredBox(
        color: colorScheme.error,
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 24),
            child: Icon(Icons.delete_outline, color: colorScheme.onError),
          ),
        ),
      ),
      child: TransactionTile(item, onTap: onTap),
    );
  }
}

/// Ligne d'une transaction : catégorie, note, montant signé.
class TransactionTile extends StatelessWidget {
  const TransactionTile(this.item, {super.key, this.onTap});

  final TransactionWithCategory item;

  /// Ouvre la modification (D1 de la phase 1.5).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (:transaction, :category) = item;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final note = transaction.note;
    return ListTile(
      onTap: onTap,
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
      title: Row(
        spacing: 8,
        children: [
          Flexible(
            child: Text(
              category?.displayName(context.l10n) ??
                  context.l10n.transactionsUnknownCategory,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // Importée d'un SMS (D6 de la phase 4.1).
          if (transaction.source == TransactionSource.sms) const SmsBadge(),
        ],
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

/// Aucun résultat avec les filtres actifs (D10 de la phase 1.6).
class _FilteredEmpty extends StatelessWidget {
  const _FilteredEmpty({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: EmptyState(
            icon: Icons.filter_alt_off_outlined,
            message: l10n.filtersEmpty,
          ),
        ),
        FilledButton.tonal(
          onPressed: onClear,
          child: Text(l10n.filtersClearFilters),
        ),
        const SizedBox(height: 88),
      ],
    );
  }
}
