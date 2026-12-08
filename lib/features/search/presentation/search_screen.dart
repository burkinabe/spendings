import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/clock.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/local_date.dart';
import '../../../core/widgets/empty_state.dart';
import '../../categories/domain/category.dart';
import '../../debts/data/debt_repository.dart' show DebtWithPersonRemaining;
import '../../debts/presentation/debts_screen.dart';
import '../../people/presentation/people_screen.dart';
import '../../transactions/presentation/transactions_screen.dart';
import '../data/search_repository.dart';
import '../domain/search_results.dart';

/// Loupe des barres d'onglets : ouvre l'écran de recherche (étape 7.1).
class SearchButton extends StatelessWidget {
  const SearchButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const Key('searchButton'),
      tooltip: context.l10n.searchOpen,
      onPressed: () => context.push(AppRoutes.search),
      icon: const Icon(Icons.search),
    );
  }
}

/// Recherche globale (étape 7.1) : un champ, des résultats groupés.
///
/// La requête reste en mémoire (D7) ; les résultats sont calculés ici, car
/// ils dépendent de la langue (noms de catégories traduits).
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setQuery(String value) {
    ref.read(searchQueryProvider.notifier).set(value);
    setState(() {});
  }

  /// Ouvre une fiche, puis relit les données : elle a pu être modifiée.
  Future<void> _open(String location) async {
    await context.push<void>(location);
    if (mounted) ref.invalidate(searchDataProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final query = ref.watch(searchQueryProvider);
    final data = ref.watch(searchDataProvider);
    final today = LocalDate.fromDateTime(ref.watch(clockProvider)());

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          key: const Key('searchField'),
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: l10n.searchHint,
            border: InputBorder.none,
          ),
          onChanged: _setQuery,
        ),
        actions: [
          if (_controller.text.isNotEmpty)
            IconButton(
              key: const Key('searchClear'),
              tooltip: l10n.searchClear,
              icon: const Icon(Icons.close),
              onPressed: () {
                _controller.clear();
                _setQuery('');
              },
            ),
        ],
      ),
      body: switch (data) {
        _ when query.trim().isEmpty => EmptyState(
          icon: Icons.search,
          message: l10n.searchHelp,
        ),
        AsyncData(:final value) => _Results(
          results: searchIn(
            value,
            query,
            categoryName: (Category c) => c.displayName(l10n),
          ),
          today: today,
          onOpen: _open,
        ),
        AsyncError() => Center(child: Text(l10n.searchLoadError)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({
    required this.results,
    required this.today,
    required this.onOpen,
  });

  final SearchResults results;
  final LocalDate today;
  final void Function(String location) onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (results.isEmpty) {
      return EmptyState(icon: Icons.search_off, message: l10n.searchNoResults);
    }
    return ListView(
      key: const Key('searchResults'),
      children: [
        if (!results.transactions.isEmpty) ...[
          _Header(l10n.searchGroupTransactions(results.transactions.total)),
          for (final entry in results.transactions.shown)
            TransactionTile(
              entry,
              onTap: () =>
                  onOpen(AppRoutes.editTransaction(entry.transaction.id)),
            ),
          if (results.transactions.truncated) const _Refine(),
        ],
        if (!results.debts.isEmpty) ...[
          _Header(l10n.searchGroupDebts(results.debts.total)),
          for (final entry in results.debts.shown)
            DebtTile(
              entry,
              status: entry.statusOn(today),
              onTap: () => onOpen(AppRoutes.debtDetail(entry.debt.id)),
            ),
          if (results.debts.truncated) const _Refine(),
        ],
        if (!results.people.isEmpty) ...[
          _Header(l10n.searchGroupPeople(results.people.total)),
          for (final result in results.people.shown)
            PersonTile(
              result.person,
              balance: result.balance,
              onTap: () => onOpen(AppRoutes.personDetail(result.person.id)),
            ),
          if (results.people.truncated) const _Refine(),
        ],
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}

class _Refine extends StatelessWidget {
  const _Refine();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        context.l10n.searchRefine,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}
