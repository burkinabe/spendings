import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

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
({Money? amount, AmountError? error}) parseExpenseAmount(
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

/// Écran plein « Nouvelle dépense » : montant, catégorie, date, note.
///
/// Se ferme avec le résultat `true` quand la dépense est enregistrée.
///
/// Saisie en 3 interactions : montant (focus automatique), catégorie,
/// Enregistrer.
class AddExpenseScreen extends ConsumerStatefulWidget {
  const AddExpenseScreen({super.key});

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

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
    final parsed = parseExpenseAmount(_amountController.text, defaultCurrency);
    setState(() {
      _amountError = parsed.error;
      _categoryMissing = _categoryId == null;
    });
    final amount = parsed.amount;
    final categoryId = _categoryId;
    if (amount == null || categoryId == null) return;

    setState(() => _saving = true);
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(transactionRepositoryProvider)
          .addExpense(
            amount: amount,
            date: _date,
            categoryId: categoryId,
            note: _noteController.text,
          );
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(l10n.addExpenseSaveError)));
      return;
    }
    if (!mounted) return;
    context.pop(true);
  }

  String? _amountErrorText(AppLocalizations l10n) => switch (_amountError) {
    AmountError.required => l10n.addExpenseAmountRequired,
    AmountError.invalid => l10n.addExpenseAmountInvalid,
    AmountError.notPositive => l10n.addExpenseAmountNotPositive,
    AmountError.tooLarge => l10n.addExpenseAmountTooLarge,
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
        title: Text(l10n.addExpenseTitle),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(l10n.addExpenseSave),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          TextField(
            key: const Key('amountField'),
            controller: _amountController,
            autofocus: true,
            keyboardType: TextInputType.numberWithOptions(
              decimal: defaultCurrency.decimalDigits > 0,
            ),
            textInputAction: TextInputAction.done,
            style: theme.textTheme.headlineMedium,
            decoration: InputDecoration(
              labelText: l10n.addExpenseAmount,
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
              l10n.addExpenseCategory,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          _CategoryGrid(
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
                l10n.addExpenseCategoryRequired,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_today_outlined),
            title: Text(l10n.addExpenseDate),
            subtitle: Text(
              _date == _today
                  ? l10n.addExpenseToday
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
              labelText: l10n.addExpenseNote,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Grille des catégories de dépense : une touche pour choisir.
class _CategoryGrid extends ConsumerWidget {
  const _CategoryGrid({required this.selectedId, required this.onSelected});

  final String? selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(
      categoriesByTypeProvider(CategoryType.expense),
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
