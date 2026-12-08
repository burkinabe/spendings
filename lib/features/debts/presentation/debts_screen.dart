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
import '../../people/domain/person.dart';
import '../../people/presentation/people_screen.dart';
import '../../search/presentation/search_screen.dart';
import '../../settings/data/settings_repository.dart';
import '../../transactions/presentation/amount_format.dart';
import '../data/debt_repository.dart';
import '../domain/debt.dart';
import '../domain/debt_arrangement.dart';
import '../domain/debt_status.dart';
import '../domain/debt_totals.dart';
import 'debt_detail_screen.dart';
import 'debt_form_screen.dart';
import 'debt_status_pill.dart';

/// Onglet Dettes : listes « Je dois » et « On me doit », chacune avec son
/// total (D1 à D8 de la phase 2.3).
class DebtsScreen extends ConsumerStatefulWidget {
  const DebtsScreen({super.key});

  @override
  ConsumerState<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends ConsumerState<DebtsScreen>
    with SingleTickerProviderStateMixin {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  late final TabController _tabs = TabController(
    length: DebtDirection.values.length,
    // Sous-onglet gardé en mémoire (D2).
    initialIndex: ref.read(debtTabProvider).index,
    vsync: this,
  )..addListener(_onTabChanged);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    ref
        .read(debtTabProvider.notifier)
        .select(DebtDirection.values[_tabs.index]);
  }

  void _openPeople() => context.go(AppRoutes.people);

  /// Ouvre le formulaire avec le sens [direction] ; affiche ensuite la liste
  /// du sens enregistré et le message (D8).
  Future<void> _add(DebtDirection direction) async {
    final result = await context.push<DebtAdded>(
      AppRoutes.newDebtWith(direction),
    );
    if (!mounted || result == null) return;
    _tabs.animateTo(result.direction.index);
    final l10n = context.l10n;
    _messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(switch (result.direction) {
            DebtDirection.iOwe => l10n.debtsSavedDebt,
            DebtDirection.owedToMe => l10n.debtsSavedLoan,
          }),
        ),
      );
  }

  void _show(SnackBar snackBar) {
    _messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }

  /// Toucher une dette ouvre son détail (D1 de la phase 2.6) ; après une
  /// suppression, message et « Annuler » pendant 5 s (D8).
  Future<void> _open(DebtWithPerson entry) async {
    final result = await context.push<DebtDeleted>(
      AppRoutes.debtDetail(entry.debt.id),
    );
    if (!mounted || result == null) return;
    final l10n = context.l10n;
    _show(
      SnackBar(
        content: Text(switch (result.direction) {
          DebtDirection.iOwe => l10n.debtsDeletedDebt,
          DebtDirection.owedToMe => l10n.debtsDeletedLoan,
        }),
        duration: const Duration(seconds: 5),
        persist: false,
        action: SnackBarAction(
          label: l10n.debtsUndo,
          onPressed: () => ref.read(debtRepositoryProvider).restore(result.id),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Sens choisi ailleurs (Accueil, D4 de la phase 3.2) : l'écran, gardé
    // en vie par l'onglet, suit.
    ref.listen(debtTabProvider, (_, direction) {
      if (_tabs.index != direction.index) _tabs.index = direction.index;
    });
    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.navDebts),
          actions: [
            const SearchButton(),
            const _SortButton(),
            // Accès aux personnes (D2 de la phase 2.1).
            IconButton(
              tooltip: l10n.peopleTitle,
              onPressed: _openPeople,
              icon: const Icon(Icons.people_outline),
            ),
          ],
          bottom: TabBar(
            controller: _tabs,
            tabs: [
              Tab(text: l10n.debtDirectionIOwe),
              Tab(text: l10n.debtDirectionOwedToMe),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton(
          tooltip: l10n.debtsAdd,
          onPressed: () => _add(DebtDirection.values[_tabs.index]),
          child: const Icon(Icons.add),
        ),
        body: TabBarView(
          controller: _tabs,
          children: [
            for (final direction in DebtDirection.values)
              _DebtList(
                direction: direction,
                onAdd: () => _add(direction),
                onTap: _open,
              ),
          ],
        ),
      ),
    );
  }
}

/// Une liste : carte de total puis lignes, ou état vide (D4, D7).
class _DebtList extends ConsumerWidget {
  const _DebtList({
    required this.direction,
    required this.onAdd,
    required this.onTap,
  });

  final DebtDirection direction;
  final VoidCallback onAdd;
  final ValueChanged<DebtWithPerson> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final iOwe = direction == DebtDirection.iOwe;
    // Jour civil de l'horloge : le statut « en retard » en dépend (D3 et D7
    // de la phase 2.5).
    final today = LocalDate.fromDateTime(ref.watch(clockProvider)());
    // Le sens a des dettes, toutes soldées et masquées (D6 de la phase 2.8).
    final allSettledHidden =
        ref.watch(allDebtsByDirectionProvider(direction)).value?.isNotEmpty ??
        false;
    return switch (ref.watch(debtsByDirectionProvider(direction))) {
      AsyncData(value: []) when allSettledHidden => EmptyState(
        key: const Key('allSettledEmpty'),
        icon: Icons.task_alt,
        message: iOwe ? l10n.debtsAllSettledIOwe : l10n.debtsAllSettledOwedToMe,
        action: FilledButton.tonalIcon(
          onPressed: () =>
              ref.read(settingsRepositoryProvider).setDebtsShowSettled(true),
          icon: const Icon(Icons.visibility_outlined),
          label: Text(l10n.debtsShowSettled),
        ),
      ),
      AsyncData(value: []) => EmptyState(
        icon: iOwe ? Icons.call_made : Icons.call_received,
        message: iOwe ? l10n.debtsEmptyIOwe : l10n.debtsEmptyOwedToMe,
        action: FilledButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add),
          label: Text(iOwe ? l10n.debtsAddDebt : l10n.debtsAddLoan),
        ),
      ),
      AsyncData(:final value) => ListView(
        key: PageStorageKey(direction),
        padding: const EdgeInsets.only(bottom: 88),
        children: [
          const _ShowSettledChip(),
          // Nombre des dettes affichées ; totaux inchangés (D2 de la phase
          // 2.8 : une soldée a un reste de 0).
          DebtTotalsCard(direction: direction, totals: totalsOf(value, today)),
          for (final entry in value)
            DebtTile(
              entry,
              status: entry.statusOn(today),
              onTap: () => onTap(entry),
            ),
        ],
      ),
      AsyncError() => Center(child: Text(l10n.debtsLoadError)),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

/// Puce « Afficher les soldées » en tête de liste, commune aux deux onglets
/// et mémorisée (D1 et D5 de la phase 2.8).
class _ShowSettledChip extends ConsumerWidget {
  const _ShowSettledChip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final show = ref.watch(debtsShowSettledProvider).value ?? false;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FilterChip(
          key: const Key('showSettledChip'),
          label: Text(context.l10n.debtsShowSettled),
          selected: show,
          onSelected: (value) =>
              ref.read(settingsRepositoryProvider).setDebtsShowSettled(value),
        ),
      ),
    );
  }
}

/// Bouton de tri de l'onglet Dettes : menu à deux choix, le choix actif
/// coché ; commun aux deux onglets et mémorisé (D3 et D5 de la phase 2.8).
class _SortButton extends ConsumerWidget {
  const _SortButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final current = ref.watch(debtsSortProvider).value ?? DebtSort.recent;
    return PopupMenuButton<DebtSort>(
      tooltip: l10n.debtsSort,
      icon: const Icon(Icons.sort),
      initialValue: current,
      onSelected: (sort) =>
          ref.read(settingsRepositoryProvider).setDebtsSort(sort),
      itemBuilder: (context) => [
        for (final sort in DebtSort.values)
          CheckedPopupMenuItem(
            value: sort,
            checked: sort == current,
            child: Text(switch (sort) {
              DebtSort.recent => l10n.debtsSortRecent,
              DebtSort.dueDate => l10n.debtsSortDueDate,
            }),
          ),
      ],
    );
  }
}

/// Montant signé selon le sens : positif pour « on me doit ».
Money _signed(DebtDirection direction, Money amount) =>
    direction == DebtDirection.owedToMe ? amount : -amount;

/// Carte de total d'une liste : reste par devise et nombre de lignes (D4).
class DebtTotalsCard extends StatelessWidget {
  const DebtTotalsCard({
    required this.direction,
    required this.totals,
    super.key,
  });

  final DebtDirection direction;
  final DebtTotals totals;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final iOwe = direction == DebtDirection.iOwe;
    return Card(
      key: Key('debtTotals:${direction.sqlName}'),
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    iOwe ? l10n.debtsTotalToPay : l10n.debtsTotalToReceive,
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    iOwe
                        ? l10n.debtsCountDebts(totals.count)
                        : l10n.debtsCountLoans(totals.count),
                    style: theme.textTheme.bodySmall,
                  ),
                  // Retards de la liste, en rouge (D6 de la phase 2.5).
                  if (totals.overdue > 0)
                    Text(
                      l10n.debtsOverdueCount(totals.overdue),
                      key: const Key('overdueCount'),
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
                for (final total in totals.byCurrency)
                  Text(
                    formatSigned(_signed(direction, total), locale),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: iOwe ? null : AppColors.of(context).income,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Ligne d'une dette : personne, statut, date et échéance, reste signé (D6
/// de la phase 2.3, D4 et D5 de la phase 2.5).
class DebtTile extends StatelessWidget {
  const DebtTile(this.entry, {required this.status, super.key, this.onTap});

  final DebtWithPerson entry;
  final DebtStatus status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final debt = entry.debt;
    final person = entry.person;
    final date = AppDateFormat.day(context, debt.date.toDateTime());
    final rest = _signed(debt.direction, entry.rest);
    // Dette soldée : grisée, mais toujours dans la liste (D5).
    final settled = status == DebtStatus.settled;
    final muted = theme.colorScheme.onSurfaceVariant;
    return ListTile(
      onTap: onTap,
      leading: ExcludeSemantics(
        child: person == null
            ? CircleAvatar(
                backgroundColor: theme.colorScheme.outline,
                foregroundColor: Colors.white,
                child: const Icon(Icons.person_outline),
              )
            : CircleAvatar(
                backgroundColor: personColor(person.id),
                foregroundColor: Colors.white,
                child: Text(personInitials(person.name)),
              ),
      ),
      title: Text(
        person?.name ?? l10n.debtsUnknownPerson,
        style: settled ? TextStyle(color: muted) : null,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          DebtStatusPill(status),
          const SizedBox(height: 2),
          Text(switch (debt.dueDate) {
            final due? => l10n.debtsRowDue(
              date,
              AppDateFormat.day(context, due.toDateTime()),
            ),
            null => date,
          }),
        ],
      ),
      trailing: Text(
        formatSigned(rest, locale),
        style: theme.textTheme.titleMedium?.copyWith(
          color: settled
              ? muted
              : rest.isPositive
              ? AppColors.of(context).income
              : null,
        ),
      ),
    );
  }
}
