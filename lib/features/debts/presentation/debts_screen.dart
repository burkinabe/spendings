import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/format/date_format.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/empty_state.dart';
import '../../people/domain/person.dart';
import '../../people/presentation/people_screen.dart';
import '../../transactions/presentation/amount_format.dart';
import '../data/debt_repository.dart';
import '../domain/debt.dart';
import 'debt_form_screen.dart';

/// Onglet Dettes : toutes les dettes et créances, la plus récente d'abord
/// (D2 et D3 de la phase 2.2 ; remplacé par deux listes à l'étape 2.3).
class DebtsScreen extends ConsumerStatefulWidget {
  const DebtsScreen({super.key});

  @override
  ConsumerState<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends ConsumerState<DebtsScreen> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  void _openPeople() => context.go(AppRoutes.people);

  Future<void> _add() async {
    final result = await context.push<DebtAdded>(AppRoutes.newDebt);
    if (!mounted || result == null) return;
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final debts = ref.watch(debtsProvider);
    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.navDebts),
          actions: [
            // Accès aux personnes (D2 de la phase 2.1).
            IconButton(
              tooltip: l10n.peopleTitle,
              onPressed: _openPeople,
              icon: const Icon(Icons.people_outline),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          tooltip: l10n.debtsAdd,
          onPressed: _add,
          child: const Icon(Icons.add),
        ),
        body: switch (debts) {
          AsyncData(value: []) => EmptyState(
            icon: Icons.handshake_outlined,
            message: l10n.debtsEmpty,
            action: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.add),
                  label: Text(l10n.debtsAdd),
                ),
                OutlinedButton.icon(
                  onPressed: _openPeople,
                  icon: const Icon(Icons.people_outline),
                  label: Text(l10n.peopleTitle),
                ),
              ],
            ),
          ),
          AsyncData(:final value) => ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [for (final entry in value) DebtTile(entry)],
          ),
          AsyncError() => Center(child: Text(l10n.debtsLoadError)),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

/// Ligne d'une dette : personne, sens et échéance, montant signé (D2).
class DebtTile extends StatelessWidget {
  const DebtTile(this.entry, {super.key});

  final DebtWithPerson entry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final debt = entry.debt;
    final person = entry.person;
    final direction = switch (debt.direction) {
      DebtDirection.iOwe => l10n.debtDirectionIOwe,
      DebtDirection.owedToMe => l10n.debtDirectionOwedToMe,
    };
    final signed = debt.signedAmount;
    return ListTile(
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
      title: Text(person?.name ?? l10n.debtsUnknownPerson),
      subtitle: Text(switch (debt.dueDate) {
        final due? => l10n.debtsRowDue(
          direction,
          AppDateFormat.day(context, due.toDateTime()),
        ),
        null => direction,
      }),
      trailing: Text(
        formatSigned(signed, locale),
        style: theme.textTheme.titleMedium?.copyWith(
          color: signed.isPositive ? AppColors.of(context).income : null,
        ),
      ),
    );
  }
}
