import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/format/date_format.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/local_date.dart';
import '../../../core/widgets/empty_state.dart';
import '../../settings/presentation/currency_sheet.dart';
import '../../transactions/presentation/transaction_form_screen.dart'
    show AmountError, parseAmount;
import '../data/debt_repository.dart';
import '../data/repayment_repository.dart';
import '../domain/debt.dart';

/// Résultat du formulaire de remboursement (D8 et D9 de la phase 2.4).
sealed class RepaymentFormResult {
  const RepaymentFormResult();
}

/// Le remboursement [id] a été enregistré : « Annuler » possible.
final class RepaymentAdded extends RepaymentFormResult {
  const RepaymentAdded(this.id);

  final String id;
}

/// La dette n'existe plus.
final class RepaymentDebtGone extends RepaymentFormResult {
  const RepaymentDebtGone();
}

enum _AmountProblem { exceeds }

/// Écran plein d'ajout d'un remboursement à la dette [debtId] : rappel de
/// la dette, montant (devise de la dette), « Tout rembourser », date, note
/// (D4 de la phase 2.4).
class RepaymentFormScreen extends ConsumerStatefulWidget {
  const RepaymentFormScreen({required this.debtId, super.key});

  final String debtId;

  @override
  ConsumerState<RepaymentFormScreen> createState() =>
      _RepaymentFormScreenState();
}

class _RepaymentFormScreenState extends ConsumerState<RepaymentFormScreen> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  DebtWithPerson? _entry;
  bool _gone = false;
  late LocalDate _date = _today;

  AmountError? _amountError;
  _AmountProblem? _amountProblem;
  bool _dateInvalid = false;
  bool _saving = false;

  LocalDate get _today => LocalDate.fromDateTime(ref.read(clockProvider)());

  bool get _loading => _entry == null && !_gone;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final entry = await ref
        .read(debtRepositoryProvider)
        .findById(widget.debtId);
    if (!mounted) return;
    setState(() {
      _entry = entry;
      _gone = entry == null;
    });
  }

  void _payAll() {
    final entry = _entry;
    if (entry == null) return;
    final locale = Localizations.localeOf(context).toLanguageTag();
    setState(() {
      _amountController.text = entry.rest.format(locale, withSymbol: false);
      _amountError = null;
      _amountProblem = null;
    });
  }

  Future<void> _pickDate() async {
    final entry = _entry;
    if (entry == null) return;
    final today = _today;
    final first = entry.debt.date;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.toDateTime(),
      firstDate: first.toDateTime(),
      lastDate: (first.isAfter(today) ? first : today).toDateTime(),
      currentDate: today.toDateTime(),
    );
    if (picked != null) {
      setState(() {
        _date = LocalDate.fromDateTime(picked);
        _dateInvalid = false;
      });
    }
  }

  Future<void> _save() async {
    final entry = _entry;
    if (_saving || entry == null) return;
    final parsed = parseAmount(_amountController.text, entry.rest.currency);
    final amount = parsed.amount;
    setState(() {
      _amountError = parsed.error;
      _amountProblem = amount != null && amount > entry.rest
          ? _AmountProblem.exceeds
          : null;
      _dateInvalid = _date.isBefore(entry.debt.date) || _date.isAfter(_today);
    });
    if (amount == null || _amountProblem != null || _dateInvalid) return;

    setState(() => _saving = true);
    final errorText = context.l10n.debtFormSaveError;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final repayment = await ref
          .read(repaymentRepositoryProvider)
          .add(
            debtId: entry.debt.id,
            amount: amount,
            date: _date,
            note: _noteController.text,
          );
      if (!mounted) return;
      context.pop(RepaymentAdded(repayment.id));
    } on RepaymentRefused catch (e) {
      if (!mounted) return;
      switch (e.reason) {
        case RepaymentRefusal.debtGone:
          context.pop(const RepaymentDebtGone());
        case RepaymentRefusal.exceedsRemaining:
          // Un autre remboursement est passé entre-temps : on relit le reste.
          await _load();
          setState(() {
            _saving = false;
            _amountProblem = _AmountProblem.exceeds;
          });
        case RepaymentRefusal.invalidDate:
          setState(() {
            _saving = false;
            _dateInvalid = true;
          });
        case RepaymentRefusal.invalidAmount:
          setState(() {
            _saving = false;
            _amountError = AmountError.invalid;
          });
      }
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(errorText)));
    }
  }

  String? _amountErrorText(AppLocalizations l10n, String locale) {
    if (_amountProblem == _AmountProblem.exceeds) {
      return l10n.repaymentExceeds(_entry!.rest.format(locale));
    }
    return switch (_amountError) {
      AmountError.required => l10n.transactionFormAmountRequired,
      AmountError.invalid => l10n.transactionFormAmountInvalid,
      AmountError.notPositive => l10n.transactionFormAmountNotPositive,
      AmountError.tooLarge => l10n.transactionFormAmountTooLarge,
      null => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final entry = _entry;
    final busy = _saving || _loading || _gone;
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (entry?.debt.direction) {
          DebtDirection.owedToMe => l10n.repaymentTitleReceived,
          _ => l10n.repaymentTitlePaid,
        }),
        actions: [
          if (!_gone)
            TextButton(
              onPressed: busy ? null : _save,
              child: Text(l10n.transactionFormSave),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: _gone
          ? EmptyState(
              icon: Icons.search_off_outlined,
              message: l10n.repaymentDebtGone,
            )
          : entry == null
          ? const Center(child: CircularProgressIndicator())
          : _buildForm(context, entry),
    );
  }

  Widget _buildForm(BuildContext context, DebtWithPerson entry) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final debt = entry.debt;
    final owedToMe = debt.direction == DebtDirection.owedToMe;
    final currency = debt.amount.currency;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Card(
          key: const Key('debtReminder'),
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.person?.name ?? l10n.debtsUnknownPerson,
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  '${owedToMe ? l10n.debtDirectionOwedToMe : l10n.debtDirectionIOwe}'
                  ' · ${AppDateFormat.day(context, debt.date.toDateTime())}',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.repaymentInitial,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    Text(debt.amount.format(locale)),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        owedToMe
                            ? l10n.debtsTotalToReceive
                            : l10n.debtsTotalToPay,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      entry.rest.format(locale),
                      key: const Key('debtRemaining'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: owedToMe ? AppColors.of(context).income : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('amountField'),
          controller: _amountController,
          autofocus: true,
          keyboardType: TextInputType.numberWithOptions(
            decimal: currency.decimalDigits > 0,
          ),
          textInputAction: TextInputAction.done,
          style: theme.textTheme.headlineMedium,
          decoration: InputDecoration(
            labelText: l10n.transactionFormAmount,
            // Devise de la dette, non modifiable (D4).
            suffixText: currencySymbol(currency, locale),
            errorText: _amountErrorText(l10n, locale),
            errorMaxLines: 2,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) {
            if (_amountError != null || _amountProblem != null) {
              setState(() {
                _amountError = null;
                _amountProblem = null;
              });
            }
          },
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const Key('payAll'),
            onPressed: _payAll,
            icon: const Icon(Icons.done_all),
            label: Text(l10n.repaymentPayAll),
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.calendar_today_outlined),
          title: Text(l10n.transactionFormDate),
          subtitle: Text(
            _dateInvalid
                ? l10n.repaymentDateInvalid
                : _date == _today
                ? l10n.transactionFormToday
                : AppDateFormat.day(context, _date.toDateTime()),
            style: _dateInvalid
                ? TextStyle(color: theme.colorScheme.error)
                : null,
          ),
          onTap: _pickDate,
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('noteField'),
          controller: _noteController,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l10n.transactionFormNote,
            border: const OutlineInputBorder(),
          ),
        ),
      ],
    );
  }
}
