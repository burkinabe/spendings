import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/format/date_format.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/empty_state.dart';
import '../../categories/data/category_repository.dart';
import '../../categories/domain/category.dart';
import '../../categories/presentation/category_icons.dart';
import '../../settings/data/settings_repository.dart';
import '../../settings/presentation/currency_sheet.dart';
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

/// Résultat du formulaire, affiché par l'onglet Transactions (D10 de la
/// phase 1.5). Fermer sans résultat (retour, ou aucun changement) n'affiche
/// rien.
sealed class TransactionFormResult {
  const TransactionFormResult();
}

/// Une nouvelle transaction de type [type] a été enregistrée.
final class TransactionAdded extends TransactionFormResult {
  const TransactionAdded(this.type);

  final TransactionType type;
}

/// La transaction modifiée a été enregistrée.
final class TransactionUpdated extends TransactionFormResult {
  const TransactionUpdated();
}

/// La transaction [id] a été supprimée (logiquement) : « Annuler » possible.
final class TransactionDeleted extends TransactionFormResult {
  const TransactionDeleted(this.id);

  final String id;
}

/// La transaction modifiée n'existe plus (D11 de la phase 1.5).
final class TransactionGone extends TransactionFormResult {
  const TransactionGone();
}

/// Écran plein de saisie ou de modification d'une transaction : type,
/// montant, catégorie, date, note.
///
/// Saisie ([transactionId] nul) : dépense en 3 interactions, montant
/// (focus automatique), catégorie, Enregistrer ; un revenu demande en plus
/// de choisir le type. Modification : formulaire pré-rempli, sans focus
/// automatique, avec une action Supprimer.
///
/// Se ferme avec un [TransactionFormResult], ou sans résultat.
class TransactionFormScreen extends ConsumerStatefulWidget {
  const TransactionFormScreen({
    super.key,
    this.initialType = TransactionType.expense,
    this.transactionId,
  });

  final TransactionType initialType;

  /// Transaction à modifier ; `null` pour une nouvelle saisie.
  final String? transactionId;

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

  /// Devise choisie dans le formulaire, ou celle de la transaction modifiée
  /// (D7 de la phase 1.8) ; `null` = devise par défaut (D6).
  Currency? _chosenCurrency;
  AmountError? _amountError;
  bool _categoryMissing = false;
  bool _saving = false;

  /// Transaction modifiée, telle que chargée (mode modification).
  Transaction? _original;

  bool get _editing => widget.transactionId != null;

  /// La transaction à modifier n'existe pas ou plus à l'ouverture.
  bool _gone = false;

  bool get _loading => _editing && _original == null && !_gone;

  LocalDate get _today => LocalDate.fromDateTime(ref.read(clockProvider)());

  @override
  void initState() {
    super.initState();
    if (widget.transactionId case final id?) _load(id);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _load(String id) async {
    final transaction = await ref
        .read(transactionRepositoryProvider)
        .findById(id);
    if (!mounted) return;
    if (transaction == null) {
      // Affiché sur place : un lien direct n'a personne pour afficher le
      // résultat (D11 de la phase 1.5).
      setState(() => _gone = true);
      return;
    }
    final locale = Localizations.localeOf(context).toLanguageTag();
    setState(() {
      _original = transaction;
      _type = transaction.type;
      _chosenCurrency = transaction.amount.currency;
      _date = transaction.date;
      _categoryId = transaction.categoryId;
      _amountController.text = transaction.amount.format(
        locale,
        withSymbol: false,
      );
      _noteController.text = transaction.note ?? '';
    });
  }

  Future<void> _pickDate() async {
    final today = _today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.toDateTime(),
      firstDate: DateTime(2000),
      // Une date future (horloge changée depuis) reste affichable.
      lastDate: (_date.isAfter(today) ? _date : today).toDateTime(),
      currentDate: today.toDateTime(),
    );
    if (picked != null) setState(() => _date = LocalDate.fromDateTime(picked));
  }

  /// Devise de la saisie : choisie, sinon le réglage (XOF le temps de le
  /// lire). Ne vaut que pour cette transaction.
  Currency get _currency =>
      _chosenCurrency ??
      ref.read(defaultCurrencyProvider).value ??
      SettingsRepository.fallbackCurrency;

  /// Le réglage n'est pas encore lu : on n'enregistre pas dans une devise
  /// qui ne serait pas la bonne.
  bool get _currencyPending =>
      _chosenCurrency == null && !ref.read(defaultCurrencyProvider).hasValue;

  /// Choix ponctuel de la devise ; ne change pas le réglage (D6). Le texte
  /// saisi est gardé et relu dans la nouvelle devise (D8).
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

  Future<void> _save() async {
    if (_saving || _currencyPending) return;
    final parsed = parseAmount(_amountController.text, _currency);
    setState(() {
      _amountError = parsed.error;
      _categoryMissing = _categoryId == null;
    });
    final amount = parsed.amount;
    final categoryId = _categoryId;
    if (amount == null || categoryId == null) return;

    final type = _type;
    final note = normalizeNote(_noteController.text);
    final original = _original;
    if (original != null &&
        original.type == type &&
        original.amount == amount &&
        original.date == _date &&
        original.categoryId == categoryId &&
        original.note == note) {
      // Aucun changement : rien n'est écrit (D4 de la phase 1.5).
      context.pop();
      return;
    }

    setState(() => _saving = true);
    final errorText = switch (type) {
      TransactionType.expense => context.l10n.transactionFormExpenseSaveError,
      TransactionType.income => context.l10n.transactionFormIncomeSaveError,
    };
    final messenger = ScaffoldMessenger.of(context);
    final repository = ref.read(transactionRepositoryProvider);
    final TransactionFormResult result;
    try {
      if (original == null) {
        await repository.addTransaction(
          type: type,
          amount: amount,
          date: _date,
          categoryId: categoryId,
          note: note,
        );
        result = TransactionAdded(type);
      } else {
        final updated = await repository.updateTransaction(
          id: original.id,
          type: type,
          amount: amount,
          date: _date,
          categoryId: categoryId,
          note: note,
        );
        result = updated ? const TransactionUpdated() : const TransactionGone();
      }
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(errorText)));
      return;
    }
    if (!mounted) return;
    context.pop(result);
  }

  /// Supprime la transaction modifiée, sans confirmation : l'onglet
  /// Transactions propose « Annuler » (D7 de la phase 1.5).
  Future<void> _delete() async {
    final original = _original;
    if (_saving || original == null) return;
    setState(() => _saving = true);
    final deleted = await ref
        .read(transactionRepositoryProvider)
        .delete(original.id);
    if (!mounted) return;
    context.pop(
      deleted ? TransactionDeleted(original.id) : const TransactionGone(),
    );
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
    // Garde le réglage lu en direct pendant la saisie.
    ref.watch(defaultCurrencyProvider);
    final busy = _saving || _loading || _gone || _currencyPending;
    return Scaffold(
      appBar: AppBar(
        title: Text(switch ((_editing, _type)) {
          (false, TransactionType.expense) => l10n.transactionFormExpenseTitle,
          (false, TransactionType.income) => l10n.transactionFormIncomeTitle,
          (true, TransactionType.expense) =>
            l10n.transactionFormEditExpenseTitle,
          (true, TransactionType.income) => l10n.transactionFormEditIncomeTitle,
        }),
        actions: [
          if (_editing && !_gone)
            IconButton(
              tooltip: l10n.commonDelete,
              onPressed: busy ? null : _delete,
              icon: const Icon(Icons.delete_outline),
            ),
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
              message: l10n.transactionsGone,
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        // Provenance d'une transaction importée (D6 de la phase 4.1).
        if (_original?.source == TransactionSource.sms) ...[
          Row(
            key: const Key('smsOrigin'),
            spacing: 8,
            children: [
              Icon(
                Icons.sms_outlined,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              Expanded(
                child: Text(
                  l10n.transactionSmsImported,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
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
          // Pas de clavier d'office en modification (D1 de la phase 1.5).
          autofocus: !_editing,
          keyboardType: TextInputType.numberWithOptions(
            decimal: currency.decimalDigits > 0,
          ),
          textInputAction: TextInputAction.done,
          style: theme.textTheme.headlineMedium?.copyWith(
            color: _type == TransactionType.income
                ? AppColors.of(context).income
                : null,
          ),
          decoration: InputDecoration(
            labelText: l10n.transactionFormAmount,
            suffixIcon: Padding(
              padding: const EdgeInsetsDirectional.only(end: 4),
              child: Tooltip(
                message: l10n.transactionFormCurrency,
                child: TextButton(
                  key: const Key('currencyButton'),
                  onPressed: _pickCurrency,
                  child: Text(currencySymbol(currency, locale)),
                ),
              ),
            ),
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
    );
  }
}

/// Grille des catégories du type choisi : une touche pour choisir.
///
/// Une catégorie choisie absente de la grille reste choisie, en tête : avec
/// son nom et la mention « archivée » si elle est archivée (D3 de la phase
/// 1.7), sinon comme « Catégorie inconnue » (D3 de la phase 1.5).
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
          if (selectedId case final id? when !value.any((c) => c.id == id))
            switch (ref.watch(categoryByIdProvider(id))) {
              AsyncData(value: final category?) => _CategoryChoice(
                category: category,
                selected: true,
                onTap: () {},
              ),
              _ => const _UnknownCategoryChoice(),
            },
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
  Widget build(BuildContext context) => _ChoiceTile(
    name: category.isArchived
        ? '${category.displayName(context.l10n)} '
              '(${context.l10n.categoryArchivedLabel})'
        : category.displayName(context.l10n),
    color: Color(category.color),
    icon: CategoryIcons.resolve(category.icon),
    selected: selected,
    onTap: onTap,
  );
}

/// Catégorie actuelle d'une transaction, introuvable dans la grille.
class _UnknownCategoryChoice extends StatelessWidget {
  const _UnknownCategoryChoice();

  @override
  Widget build(BuildContext context) => _ChoiceTile(
    name: context.l10n.transactionsUnknownCategory,
    color: Theme.of(context).colorScheme.outline,
    icon: CategoryIcons.fallback,
    selected: true,
  );
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.name,
    required this.color,
    required this.icon,
    required this.selected,
    this.onTap,
  });

  final String name;
  final Color color;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Semantics(
      button: onTap != null,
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
                backgroundColor: color,
                foregroundColor: Colors.white,
                child: Icon(selected ? Icons.check : icon, size: 20),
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
