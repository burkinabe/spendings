import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/format/date_format.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../categories/data/category_repository.dart';
import '../../categories/domain/category.dart';
import '../../categories/presentation/category_icons.dart';
import '../data/transaction_repository.dart';
import '../domain/transaction.dart';

/// Erreur de saisie du montant.
enum AmountError { required, invalid, notPositive, tooLarge }

/// Lit le montant saisi : un [Money] valide, ou l'erreur à afficher.
({Money? amount, AmountError? error}) parseAmount(
  String text,
  Currency currency,
) {
  if (text.trim().isEmpty) return (amount: null, error: AmountError.required);
  final amount = Money.tryParse(text, currency);
  if (amount == null) return (amount: null, error: AmountError.invalid);
  if (!amount.isPositive) {
    return (amount: null, error: AmountError.notPositive);
  }
  if (amount.minorUnits > maxAmountMinorUnits) {
    return (amount: null, error: AmountError.tooLarge);
  }
  return (amount: amount, error: null);
}

/// Écran plein « Nouvelle dépense » / « Nouveau revenu » : type, montant,
/// catégorie, date, note.
///
/// Se ferme avec le type enregistré quand la transaction est enregistrée.
///
/// Dépense en 3 interactions : montant (focus automatique), catégorie,
/// Enregistrer ; un revenu demande en plus de choisir le type.
class TransactionFormScreen extends ConsumerStatefulWidget {
  const TransactionFormScreen({
    super.key,
    this.initialType = TransactionType.expense,
  });

  final TransactionType initialType;

  @override
  ConsumerState<TransactionFormScreen> createState() =>
      _TransactionFormScreenState();
}

class _TransactionFormScreenState extends ConsumerState<TransactionFormScreen> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  late TransactionType _type = widget.initialType;
  late LocalDate _date = _today;
  String? _categoryId;
  AmountError? _amountError;
  bool _categoryMissing = false;
  bool _saving = false;

  LocalDate get _today => LocalDate.fromDateTime(ref.read(clockProvider)());

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = _today.toDateTime();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.toDateTime(),
      firstDate: DateTime(2000),
      lastDate: today,
      currentDate: today,
    );
    if (picked != null) setState(() => _date = LocalDate.fromDateTime(picked));
  }

  Future<void> _save() async {
    if (_saving) return;
    final parsed = parseAmount(_amountController.text, defaultCurrency);
    setState(() {
      _amountError = parsed.error;
      _categoryMissing = _categoryId == null;
    });
    final amount = parsed.amount;
    final categoryId = _categoryId;
    if (amount == null || categoryId == null) return;

    setState(() => _saving = true);
    final type = _type;
    final errorText = switch (type) {
      TransactionType.expense => context.l10n.transactionFormExpenseSaveError,
      TransactionType.income => context.l10n.transactionFormIncomeSaveError,
    };
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(transactionRepositoryProvider)
          .addTransaction(
            type: type,
            amount: amount,
            date: _date,
            categoryId: categoryId,
            note: _noteController.text,
          );
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(errorText)));
      return;
    }
    if (!mounted) return;
    context.pop(type);
  }

  /// Change de type : garde montant, date et note, efface la catégorie
  /// (D2 de la phase 1.4).
  void _setType(TransactionType type) {
    if (type == _type) return;
    setState(() {
      _type = type;
      _categoryId = null;
      _categoryMissing = false;
    });
  }

  String? _amountErrorText(AppLocalizations l10n) => switch (_amountError) {
    AmountError.required => l10n.transactionFormAmountRequired,
    AmountError.invalid => l10n.transactionFormAmountInvalid,
    AmountError.notPositive => l10n.transactionFormAmountNotPositive,
    AmountError.tooLarge => l10n.transactionFormAmountTooLarge,
    null => null,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final currencySymbol = NumberFormat.simpleCurrency(
      locale: locale,
      name: defaultCurrency.code,
    ).currencySymbol;

    return Scaffold(
      appBar: AppBar(
        title: Text(switch (_type) {
          TransactionType.expense => l10n.transactionFormExpenseTitle,
          TransactionType.income => l10n.transactionFormIncomeTitle,
        }),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(l10n.transactionFormSave),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          SegmentedButton<TransactionType>(
            key: const Key('typeSelector'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: TransactionType.expense,
                icon: const Icon(Icons.remove),
                label: Text(l10n.transactionFormTypeExpense),
              ),
              ButtonSegment(
                value: TransactionType.income,
                icon: const Icon(Icons.add),
                label: Text(l10n.transactionFormTypeIncome),
              ),
            ],
            selected: {_type},
            onSelectionChanged: (selection) => _setType(selection.single),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('amountField'),
            controller: _amountController,
            autofocus: true,
            keyboardType: TextInputType.numberWithOptions(
              decimal: defaultCurrency.decimalDigits > 0,
            ),
            textInputAction: TextInputAction.done,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: _type == TransactionType.income
                  ? AppColors.of(context).income
                  : null,
            ),
            decoration: InputDecoration(
              labelText: l10n.transactionFormAmount,
              suffixText: currencySymbol,
              errorText: _amountErrorText(l10n),
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) {
              if (_amountError != null) setState(() => _amountError = null);
            },
          ),
          const SizedBox(height: 24),
          Semantics(
            header: true,
            child: Text(
              l10n.transactionFormCategory,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          _CategoryGrid(
            type: _type,
            selectedId: _categoryId,
            onSelected: (id) => setState(() {
              _categoryId = id;
              _categoryMissing = false;
            }),
          ),
          if (_categoryMissing)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l10n.transactionFormCategoryRequired,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_today_outlined),
            title: Text(l10n.transactionFormDate),
            subtitle: Text(
              _date == _today
                  ? l10n.transactionFormToday
                  : AppDateFormat.day(context, _date.toDateTime()),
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
      ),
    );
  }
}

/// Grille des catégories du type choisi : une touche pour choisir.
class _CategoryGrid extends ConsumerWidget {
  const _CategoryGrid({
    required this.type,
    required this.selectedId,
    required this.onSelected,
  });

  final TransactionType type;
  final String? selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(
      categoriesByTypeProvider(switch (type) {
        TransactionType.expense => CategoryType.expense,
        TransactionType.income => CategoryType.income,
      }),
    );
    return switch (categories) {
      AsyncData(:final value) => Wrap(
        spacing: 4,
        runSpacing: 8,
        children: [
          for (final category in value)
            _CategoryChoice(
              category: category,
              selected: category.id == selectedId,
              onTap: () => onSelected(category.id),
            ),
        ],
      ),
      AsyncError() => Text(
        context.l10n.categoriesLoadError,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _CategoryChoice extends StatelessWidget {
  const _CategoryChoice({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final Category category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final name = category.displayName(context.l10n);
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 84,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: selected ? colorScheme.secondaryContainer : null,
            border: Border.all(
              color: selected ? colorScheme.primary : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            children: [
              CircleAvatar(
                backgroundColor: Color(category.color),
                foregroundColor: Colors.white,
                child: Icon(
                  selected ? Icons.check : CategoryIcons.resolve(category.icon),
                  size: 20,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
