import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/clock.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/local_date.dart';
import '../../../core/widgets/empty_state.dart';
import '../../debts/data/debt_repository.dart';
import '../../debts/domain/debt.dart';
import '../../debts/presentation/debt_detail_screen.dart';
import '../../debts/presentation/debts_screen.dart';
import '../data/person_repository.dart';
import '../domain/person.dart';
import 'people_screen.dart';
import 'person_balance_text.dart';
import 'person_form_screen.dart';

/// Détail d'une personne : solde net, ses dettes et créances (D6 de la
/// phase 2.7).
///
/// Se ferme avec un [PersonDeleted] ou un [PersonGone] venu du formulaire
/// de la personne (D7), affiché par l'écran Personnes ; sinon sans
/// résultat.
class PersonDetailScreen extends ConsumerStatefulWidget {
  const PersonDetailScreen({required this.personId, super.key});

  final String personId;

  @override
  ConsumerState<PersonDetailScreen> createState() => _PersonDetailScreenState();
}

class _PersonDetailScreenState extends ConsumerState<PersonDetailScreen> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  void _show(SnackBar snackBar) {
    _messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }

  /// « Modifier » ouvre la fiche (D7) ; suppression et disparition sont
  /// relayées à l'écran Personnes.
  Future<void> _edit() async {
    final result = await context.push<PersonFormResult>(
      AppRoutes.editPerson(widget.personId),
    );
    if (!mounted) return;
    switch (result) {
      case PersonDeleted() || PersonGone():
        context.pop(result);
      case PersonUpdated():
        _show(SnackBar(content: Text(context.l10n.peopleUpdated)));
      case PersonAdded() || null:
        break;
    }
  }

  /// Toucher une dette ouvre son détail ; après une suppression, message
  /// et « Annuler » pendant 5 s (comme D8 de la phase 2.6).
  Future<void> _openDebt(DebtWithPerson entry) async {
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
    final person = ref.watch(personByIdProvider(widget.personId));
    final found = person.value != null;
    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.personDetailTitle),
          actions: [
            if (found)
              IconButton(
                tooltip: l10n.personDetailEdit,
                onPressed: _edit,
                icon: const Icon(Icons.edit_outlined),
              ),
          ],
        ),
        body: switch (person) {
          AsyncData(value: final found?) => _DetailBody(
            person: found,
            onOpenDebt: _openDebt,
          ),
          // Introuvable ou supprimée (D9).
          AsyncData() || AsyncError() => EmptyState(
            icon: Icons.search_off_outlined,
            message: l10n.peopleGone,
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({required this.person, required this.onOpenDebt});

  final Person person;
  final ValueChanged<DebtWithPerson> onOpenDebt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final today = LocalDate.fromDateTime(ref.watch(clockProvider)());
    final balance = ref.watch(personBalanceProvider(person.id)).value;
    final debts = ref.watch(debtsForPersonProvider(person.id));

    List<Widget> section(DebtDirection direction, List<DebtWithPerson> all) {
      final entries = [
        for (final e in all)
          if (e.debt.direction == direction) e,
      ];
      // Section vide masquée (D6).
      if (entries.isEmpty) return const [];
      return [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(
            direction == DebtDirection.iOwe
                ? l10n.debtDirectionIOwe
                : l10n.debtDirectionOwedToMe,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
        for (final entry in entries)
          DebtTile(
            entry,
            status: entry.statusOn(today),
            onTap: () => onOpenDebt(entry),
          ),
      ];
    }

    return ListView(
      padding: const EdgeInsets.only(top: 16, bottom: 32),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: CircleAvatar(
                  radius: 28,
                  backgroundColor: personColor(person.id),
                  foregroundColor: Colors.white,
                  child: Text(personInitials(person.name)),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(person.name, style: theme.textTheme.titleLarge),
                    if (person.phone case final phone?)
                      Text(phone, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 8),
                    if (balance != null)
                      PersonBalanceText(
                        balance,
                        key: const Key('personBalance'),
                        style: theme.textTheme.headlineSmall,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        ...switch (debts) {
          AsyncData(value: []) => [
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                l10n.personDetailNoDebts,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
          AsyncData(:final value) => [
            ...section(DebtDirection.iOwe, value),
            ...section(DebtDirection.owedToMe, value),
          ],
          AsyncError() => [
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text(l10n.debtsLoadError, textAlign: TextAlign.center),
            ),
          ],
          _ => const [
            Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
        },
      ],
    );
  }
}
