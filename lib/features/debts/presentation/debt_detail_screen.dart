import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/format/date_format.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/local_date.dart';
import '../../../core/widgets/empty_state.dart';
import '../../people/domain/person.dart';
import '../../people/presentation/people_screen.dart';
import '../data/debt_repository.dart';
import '../data/repayment_repository.dart';
import '../domain/debt.dart';
import '../domain/debt_status.dart';
import '../domain/repayment.dart';
import 'debt_form_screen.dart';
import 'debt_status_pill.dart';
import 'repayment_form_screen.dart';

/// La dette [id], de sens [direction], a été supprimée avec ses
/// remboursements : l'onglet Dettes propose « Annuler » (D8 de la phase 2.6).
final class DebtDeleted {
  const DebtDeleted(this.id, this.direction);

  final String id;
  final DebtDirection direction;
}

/// Détail d'une dette : résumé, statut, remboursement, historique ;
/// modifier et supprimer (D1 à D5 et D8 de la phase 2.6).
///
/// Se ferme avec un [DebtDeleted] après une suppression, sinon sans
/// résultat.
class DebtDetailScreen extends ConsumerStatefulWidget {
  const DebtDetailScreen({required this.debtId, super.key});

  final String debtId;

  @override
  ConsumerState<DebtDetailScreen> createState() => _DebtDetailScreenState();
}

class _DebtDetailScreenState extends ConsumerState<DebtDetailScreen> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  bool _busy = false;

  void _show(SnackBar snackBar) {
    _messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }

  /// Message avec « Annuler » pendant 5 s.
  SnackBar _undoable(String message, String undo, VoidCallback onUndo) =>
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 5),
        persist: false,
        action: SnackBarAction(label: undo, onPressed: onUndo),
      );

  Future<void> _repay() async {
    final result = await context.push<RepaymentFormResult>(
      AppRoutes.repayDebt(widget.debtId),
    );
    if (!mounted) return;
    final l10n = context.l10n;
    switch (result) {
      case RepaymentAdded(:final id):
        _show(
          _undoable(
            l10n.repaymentSaved,
            l10n.repaymentUndo,
            () => ref.read(repaymentRepositoryProvider).delete(id),
          ),
        );
      case RepaymentDebtGone():
        _show(SnackBar(content: Text(l10n.repaymentDebtGone)));
      case null:
        break;
    }
  }

  Future<void> _edit(DebtDirection direction) async {
    final result = await context.push<Object>(
      AppRoutes.editDebt(widget.debtId),
    );
    if (!mounted || result is! DebtUpdated) return;
    final l10n = context.l10n;
    _show(
      SnackBar(
        content: Text(switch (result.direction) {
          DebtDirection.iOwe => l10n.debtsUpdatedDebt,
          DebtDirection.owedToMe => l10n.debtsUpdatedLoan,
        }),
      ),
    );
  }

  /// Supprime la dette et ses remboursements, sans confirmation (D8).
  Future<void> _delete(DebtDirection direction) async {
    if (_busy) return;
    setState(() => _busy = true);
    final deleted = await ref
        .read(debtRepositoryProvider)
        .delete(widget.debtId);
    if (!mounted) return;
    if (deleted) {
      context.pop(DebtDeleted(widget.debtId, direction));
    } else {
      setState(() => _busy = false);
    }
  }

  /// Supprime un remboursement, avec « Annuler » (D5).
  Future<void> _deleteRepayment(Repayment repayment) async {
    final repository = ref.read(repaymentRepositoryProvider);
    if (!await repository.delete(repayment.id) || !mounted) return;
    final l10n = context.l10n;
    _show(
      _undoable(l10n.repaymentDeleted, l10n.repaymentUndo, () async {
        try {
          await repository.restore(repayment.id);
        } on RepaymentRefused {
          if (mounted) {
            _show(SnackBar(content: Text(l10n.repaymentRestoreRefused)));
          }
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final entry = ref.watch(debtByIdProvider(widget.debtId));
    final direction = entry.value?.debt.direction;
    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        appBar: AppBar(
          title: Text(switch (direction) {
            DebtDirection.owedToMe => l10n.debtDetailTitleLoan,
            _ => l10n.debtDetailTitleDebt,
          }),
          actions: [
            if (direction != null) ...[
              IconButton(
                tooltip: l10n.debtDetailEdit,
                onPressed: _busy ? null : () => _edit(direction),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: l10n.commonDelete,
                onPressed: _busy ? null : () => _delete(direction),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ],
        ),
        body: switch (entry) {
          AsyncData(value: final found?) => _DetailBody(
            entry: found,
            onRepay: _repay,
            onDeleteRepayment: _deleteRepayment,
          ),
          AsyncData() || AsyncError() => EmptyState(
            icon: Icons.search_off_outlined,
            message: l10n.repaymentDebtGone,
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({
    required this.entry,
    required this.onRepay,
    required this.onDeleteRepayment,
  });

  final DebtWithPerson entry;
  final VoidCallback onRepay;
  final ValueChanged<Repayment> onDeleteRepayment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final debt = entry.debt;
    final person = entry.person;
    final owedToMe = debt.direction == DebtDirection.owedToMe;
    final today = LocalDate.fromDateTime(ref.watch(clockProvider)());
    final status = entry.statusOn(today);
    final history = ref.watch(repaymentsForDebtProvider(debt.id));
    String day(LocalDate date) => AppDateFormat.day(context, date.toDateTime());

    Widget amountRow(
      String label,
      String value, {
      Key? key,
      TextStyle? style,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Text(value, key: key, style: style),
        ],
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Row(
          children: [
            ExcludeSemantics(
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
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person?.name ?? l10n.debtsUnknownPerson,
                    style: theme.textTheme.titleLarge,
                  ),
                  Text(
                    owedToMe
                        ? l10n.debtDirectionOwedToMe
                        : l10n.debtDirectionIOwe,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            DebtStatusPill(status),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                amountRow(l10n.repaymentInitial, debt.amount.format(locale)),
                amountRow(
                  l10n.debtDetailRepaid,
                  entry.repaid.format(locale),
                  key: const Key('detailRepaid'),
                ),
                const Divider(),
                amountRow(
                  owedToMe ? l10n.debtsTotalToReceive : l10n.debtsTotalToPay,
                  entry.rest.format(locale),
                  key: const Key('detailRest'),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: owedToMe && entry.rest.isPositive
                        ? AppColors.of(context).income
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.calendar_today_outlined),
          title: Text(l10n.transactionFormDate),
          subtitle: Text(day(debt.date)),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event_outlined),
          title: Text(l10n.debtFormDueDate),
          subtitle: Text(switch (debt.dueDate) {
            final due? => day(due),
            null => l10n.debtDetailNoDue,
          }),
        ),
        if (debt.note case final note?)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.notes_outlined),
            title: Text(l10n.transactionFormNote),
            subtitle: Text(note),
          ),
        const SizedBox(height: 8),
        if (status == DebtStatus.settled)
          Center(
            key: const Key('settledLabel'),
            child: Chip(
              avatar: Icon(
                Icons.check_circle,
                color: AppColors.of(context).income,
              ),
              label: Text(l10n.debtDetailSettled),
            ),
          )
        else
          FilledButton.icon(
            key: const Key('addRepayment'),
            onPressed: onRepay,
            icon: const Icon(Icons.add),
            label: Text(l10n.debtDetailAddRepayment),
          ),
        const SizedBox(height: 24),
        Semantics(
          header: true,
          child: Text(
            l10n.debtDetailHistory,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 4),
        ...switch (history) {
          AsyncData(value: []) => [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                l10n.debtDetailNoRepayments,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
          AsyncData(:final value) => [
            for (final repayment in value)
              ListTile(
                key: Key('repayment:${repayment.id}'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.payments_outlined),
                title: Text(repayment.amount.format(locale)),
                subtitle: Text(
                  [day(repayment.date), ?repayment.note].join(' · '),
                ),
                trailing: IconButton(
                  tooltip: l10n.debtDetailDeleteRepayment,
                  onPressed: () => onDeleteRepayment(repayment),
                  icon: const Icon(Icons.delete_outline),
                ),
              ),
          ],
          _ => [const Center(child: CircularProgressIndicator())],
        },
      ],
    );
  }
}
