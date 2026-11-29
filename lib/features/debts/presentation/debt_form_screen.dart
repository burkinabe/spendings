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
import '../../people/data/person_repository.dart';
import '../../people/domain/person.dart';
import '../../people/presentation/people_screen.dart';
import '../../people/presentation/person_form_screen.dart';
import '../../settings/data/settings_repository.dart';
import '../../settings/presentation/currency_sheet.dart';
import '../../transactions/presentation/transaction_form_screen.dart'
    show AmountError, parseAmount;
import '../data/debt_repository.dart';
import '../domain/debt.dart';

/// Une dette ou une créance a été enregistrée dans le sens [direction]
/// (message de l'onglet Dettes, D8 de la phase 2.2).
final class DebtAdded {
  const DebtAdded(this.direction);

  final DebtDirection direction;
}

/// La dette modifiée a été enregistrée, avec le sens [direction] (D6 de la
/// phase 2.6).
final class DebtUpdated {
  const DebtUpdated(this.direction);

  final DebtDirection direction;
}

enum _AmountProblem { belowRepaid }

/// Écran plein d'enregistrement d'une dette ou d'une créance : sens,
/// personne, montant et devise, date, échéance, note (D4 de la phase 2.2).
///
/// Avec [debtId], le formulaire modifie cette dette (D6 et D7 de la phase
/// 2.6). Se ferme avec un [DebtAdded] ou un [DebtUpdated], ou sans résultat.
class DebtFormScreen extends ConsumerStatefulWidget {
  const DebtFormScreen({
    super.key,
    this.initialDirection = DebtDirection.iOwe,
    this.debtId,
  });

  /// Sens préselectionné (celui de la liste affichée, D8 de la phase 2.3).
  final DebtDirection initialDirection;

  /// Dette à modifier ; `null` pour un nouvel enregistrement.
  final String? debtId;

  @override
  ConsumerState<DebtFormScreen> createState() => _DebtFormScreenState();
}

class _DebtFormScreenState extends ConsumerState<DebtFormScreen> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  late DebtDirection _direction = widget.initialDirection;
  String? _personId;
  Currency? _chosenCurrency;
  late LocalDate _date = _today;
  LocalDate? _dueDate;

  bool _personMissing = false;
  AmountError? _amountError;
  _AmountProblem? _amountProblem;
  bool _dueBeforeDate = false;
  bool _dateAfterRepayment = false;
  bool _saving = false;

  /// Dette modifiée telle que chargée, avec son total remboursé.
  DebtWithPerson? _original;

  /// Jour du premier remboursement de la dette modifiée.
  LocalDate? _firstRepayment;

  bool _gone = false;

  bool get _editing => widget.debtId != null;

  bool get _loading => _editing && _original == null && !_gone;

  /// Des remboursements existent : devise figée (D7 de la phase 2.6).
  bool get _repaid => _original?.repaid.isPositive ?? false;

  LocalDate get _today => LocalDate.fromDateTime(ref.read(clockProvider)());

  /// Devise choisie, sinon le réglage (D6).
  Currency get _currency =>
      _chosenCurrency ??
      ref.read(defaultCurrencyProvider).value ??
      SettingsRepository.fallbackCurrency;

  bool get _currencyPending =>
      _chosenCurrency == null && !ref.read(defaultCurrencyProvider).hasValue;

  @override
  void initState() {
    super.initState();
    if (widget.debtId case final id?) _load(id);
  }

  Future<void> _load(String id) async {
    final repository = ref.read(debtRepositoryProvider);
    final entry = await repository.findById(id);
    final first = await repository.firstRepaymentDate(id);
    if (!mounted) return;
    if (entry == null) {
      setState(() => _gone = true);
      return;
    }
    final debt = entry.debt;
    final locale = Localizations.localeOf(context).toLanguageTag();
    setState(() {
      _original = entry;
      _firstRepayment = first;
      _direction = debt.direction;
      _personId = debt.personId;
      _chosenCurrency = debt.amount.currency;
      _date = debt.date;
      _dueDate = debt.dueDate;
      _amountController.text = debt.amount.format(locale, withSymbol: false);
      _noteController.text = debt.note ?? '';
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickPerson() async {
    final choice = await showModalBottomSheet<_PersonChoice>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => const _PersonSheet(),
    );
    if (!mounted) return;
    switch (choice) {
      case _Existing(:final id):
        setState(() {
          _personId = id;
          _personMissing = false;
        });
      case _NewPerson():
        // Formulaire de 2.1 ; la personne créée est choisie au retour (D5).
        final result = await context.push<PersonFormResult>(
          AppRoutes.newPerson,
        );
        if (result case PersonAdded(:final id) when mounted) {
          setState(() {
            _personId = id;
            _personMissing = false;
          });
        }
      case null:
        break;
    }
  }

  Future<void> _pickCurrency() async {
    final chosen = await showCurrencySheet(
      context,
      title: context.l10n.transactionFormCurrency,
      selected: _currency,
    );
    if (chosen != null && mounted) {
      setState(() {
        _chosenCurrency = chosen;
        _amountError = null;
      });
    }
  }

  Future<void> _pickDate() async {
    final today = _today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.toDateTime(),
      firstDate: DateTime(2000),
      lastDate: (_date.isAfter(today) ? _date : today).toDateTime(),
      currentDate: today.toDateTime(),
    );
    if (picked != null) {
      setState(() {
        _date = LocalDate.fromDateTime(picked);
        _dueBeforeDate = false;
        _dateAfterRepayment = false;
      });
    }
  }

  Future<void> _pickDueDate() async {
    final first = _date.toDateTime();
    final initial = _dueDate?.toDateTime() ?? first;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(first) ? first : initial,
      firstDate: first,
      lastDate: DateTime(first.year + 30),
      currentDate: _today.toDateTime(),
    );
    if (picked != null) {
      setState(() {
        _dueDate = LocalDate.fromDateTime(picked);
        _dueBeforeDate = false;
      });
    }
  }

  Future<void> _save() async {
    if (_saving || _currencyPending) return;
    final parsed = parseAmount(_amountController.text, _currency);
    final dueDate = _dueDate;
    final original = _original;
    final amount = parsed.amount;
    final first = _firstRepayment;
    setState(() {
      _personMissing = _personId == null;
      _amountError = parsed.error;
      _amountProblem =
          original != null &&
              amount != null &&
              original.repaid.isPositive &&
              amount < original.repaid
          ? _AmountProblem.belowRepaid
          : null;
      _dueBeforeDate = dueDate != null && dueDate.isBefore(_date);
      _dateAfterRepayment = first != null && _date.isAfter(first);
    });
    final personId = _personId;
    if (personId == null ||
        amount == null ||
        _amountProblem != null ||
        _dueBeforeDate ||
        _dateAfterRepayment) {
      return;
    }

    final note = _noteController.text.trim().isEmpty
        ? null
        : _noteController.text.trim();
    if (original != null) {
      final debt = original.debt;
      if (debt.direction == _direction &&
          debt.personId == personId &&
          debt.amount == amount &&
          debt.date == _date &&
          debt.dueDate == dueDate &&
          debt.note == note) {
        // Aucun changement : rien n'est écrit (D6 de la phase 2.6).
        context.pop();
        return;
      }
    }

    setState(() => _saving = true);
    final errorText = context.l10n.debtFormSaveError;
    final messenger = ScaffoldMessenger.of(context);
    final repository = ref.read(debtRepositoryProvider);
    try {
      if (original == null) {
        await repository.add(
          direction: _direction,
          personId: personId,
          amount: amount,
          date: _date,
          dueDate: dueDate,
          note: _noteController.text,
        );
      } else {
        await repository.update(
          id: original.debt.id,
          direction: _direction,
          personId: personId,
          amount: amount,
          date: _date,
          dueDate: dueDate,
          note: _noteController.text,
        );
      }
    } on DebtUpdateRefused catch (e) {
      if (!mounted) return;
      if (e.reason == DebtUpdateRefusal.debtGone) {
        setState(() => _gone = true);
        return;
      }
      // Un remboursement est passé entre-temps : on relit et on montre
      // l'erreur correspondante.
      await _load(original!.debt.id);
      if (!mounted) return;
      setState(() {
        _saving = false;
        switch (e.reason) {
          case DebtUpdateRefusal.belowRepaid:
          case DebtUpdateRefusal.currencyLocked:
            _amountProblem = _AmountProblem.belowRepaid;
          case DebtUpdateRefusal.dateAfterFirstRepayment:
            _dateAfterRepayment = true;
          case DebtUpdateRefusal.debtGone:
            break;
        }
      });
      return;
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(errorText)));
      return;
    }
    if (!mounted) return;
    context.pop(
      original == null ? DebtAdded(_direction) : DebtUpdated(_direction),
    );
  }

  String? _amountErrorText(AppLocalizations l10n, String locale) {
    if (_amountProblem == _AmountProblem.belowRepaid) {
      return l10n.debtFormBelowRepaid(_original!.repaid.format(locale));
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
    ref.watch(defaultCurrencyProvider);
    final busy = _saving || _currencyPending || _loading || _gone;
    return Scaffold(
      appBar: AppBar(
        title: Text(switch ((_editing, _direction)) {
          (false, _) => l10n.debtFormTitle,
          (true, DebtDirection.iOwe) => l10n.debtFormEditTitleDebt,
          (true, DebtDirection.owedToMe) => l10n.debtFormEditTitleLoan,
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
          : _loading
          ? const Center(child: CircularProgressIndicator())
          : _buildForm(context),
    );
  }

  Widget _buildForm(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final currency = _currency;
    final people = ref.watch(peopleProvider).value ?? const <Person>[];
    final person = people.where((p) => p.id == _personId).firstOrNull;
    final dueDate = _dueDate;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        SegmentedButton<DebtDirection>(
          key: const Key('directionSelector'),
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: DebtDirection.iOwe,
              icon: const Icon(Icons.call_made),
              label: Text(l10n.debtDirectionIOwe),
            ),
            ButtonSegment(
              value: DebtDirection.owedToMe,
              icon: const Icon(Icons.call_received),
              label: Text(l10n.debtDirectionOwedToMe),
            ),
          ],
          selected: {_direction},
          onSelectionChanged: (selection) =>
              setState(() => _direction = selection.single),
        ),
        const SizedBox(height: 16),
        ListTile(
          key: const Key('personField'),
          contentPadding: EdgeInsets.zero,
          leading: person == null
              ? const CircleAvatar(child: Icon(Icons.person_outline))
              : ExcludeSemantics(
                  child: CircleAvatar(
                    backgroundColor: personColor(person.id),
                    foregroundColor: Colors.white,
                    child: Text(personInitials(person.name)),
                  ),
                ),
          title: Text(l10n.debtFormPerson),
          subtitle: Text(
            person?.name ?? l10n.debtFormChoosePerson,
            style: _personMissing
                ? TextStyle(color: theme.colorScheme.error)
                : null,
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: _pickPerson,
        ),
        if (_personMissing)
          Text(
            l10n.debtFormPersonRequired,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('amountField'),
          controller: _amountController,
          keyboardType: TextInputType.numberWithOptions(
            decimal: currency.decimalDigits > 0,
          ),
          textInputAction: TextInputAction.done,
          style: theme.textTheme.headlineMedium?.copyWith(
            color: _direction == DebtDirection.owedToMe
                ? AppColors.of(context).income
                : null,
          ),
          decoration: InputDecoration(
            labelText: l10n.transactionFormAmount,
            errorText: _amountErrorText(l10n, locale),
            errorMaxLines: 2,
            border: const OutlineInputBorder(),
            suffixIcon: Padding(
              padding: const EdgeInsetsDirectional.only(end: 4),
              child: Tooltip(
                // Devise figée si des remboursements existent (D7 de 2.6).
                message: _repaid
                    ? l10n.debtFormCurrencyLocked
                    : l10n.transactionFormCurrency,
                child: TextButton(
                  key: const Key('currencyButton'),
                  onPressed: _repaid ? null : _pickCurrency,
                  child: Text(currencySymbol(currency, locale)),
                ),
              ),
            ),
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
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.calendar_today_outlined),
          title: Text(l10n.transactionFormDate),
          subtitle: Text(
            _dateAfterRepayment
                ? l10n.debtFormDateAfterRepayment
                : _date == _today
                ? l10n.transactionFormToday
                : AppDateFormat.day(context, _date.toDateTime()),
            style: _dateAfterRepayment
                ? TextStyle(color: theme.colorScheme.error)
                : null,
          ),
          onTap: _pickDate,
        ),
        if (dueDate == null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: const Key('addDueDate'),
              onPressed: _pickDueDate,
              icon: const Icon(Icons.event_outlined),
              label: Text(l10n.debtFormAddDueDate),
            ),
          )
        else
          ListTile(
            key: const Key('dueDateField'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_outlined),
            title: Text(l10n.debtFormDueDate),
            subtitle: Text(
              _dueBeforeDate
                  ? l10n.debtFormDueBeforeDate
                  : AppDateFormat.day(context, dueDate.toDateTime()),
              style: _dueBeforeDate
                  ? TextStyle(color: theme.colorScheme.error)
                  : null,
            ),
            trailing: IconButton(
              tooltip: l10n.debtFormRemoveDueDate,
              onPressed: () => setState(() {
                _dueDate = null;
                _dueBeforeDate = false;
              }),
              icon: const Icon(Icons.close),
            ),
            onTap: _pickDueDate,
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

sealed class _PersonChoice {
  const _PersonChoice();
}

final class _Existing extends _PersonChoice {
  const _Existing(this.id);

  final String id;
}

final class _NewPerson extends _PersonChoice {
  const _NewPerson();
}

/// Feuille de choix de la personne, avec « Nouvelle personne » en tête (D5).
class _PersonSheet extends ConsumerWidget {
  const _PersonSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final people = ref.watch(peopleProvider).value ?? const <Person>[];
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Semantics(
                header: true,
                child: Text(
                  l10n.debtFormChoosePerson,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    key: const Key('newPerson'),
                    leading: const CircleAvatar(
                      child: Icon(Icons.person_add_alt_1),
                    ),
                    title: Text(l10n.personFormNewTitle),
                    onTap: () => Navigator.of(context).pop(const _NewPerson()),
                  ),
                  for (final person in people)
                    PersonTile(
                      person,
                      onTap: () =>
                          Navigator.of(context).pop(_Existing(person.id)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
