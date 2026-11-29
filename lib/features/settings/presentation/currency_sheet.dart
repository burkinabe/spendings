import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/money/money.dart';

/// Symbole affiché pour [currency] dans la langue [locale] (« CFA », « € »),
/// le même que dans les montants formatés (D9 de la phase 1.8).
String currencySymbol(Currency currency, String locale) =>
    NumberFormat.simpleCurrency(
      locale: locale,
      name: currency.code,
    ).currencySymbol;

/// « Euro · EUR » : nom localisé et code.
String currencyLabel(BuildContext context, Currency currency) {
  final l10n = context.l10n;
  return l10n.currencyLabel(l10n.currencyName(currency.code), currency.code);
}

/// Feuille du bas de choix d'une devise parmi [Currency.all], [selected]
/// cochée (D5 et D6 de la phase 1.8) ; renvoie la devise touchée, ou `null`
/// si la feuille est fermée sans choix. [note] s'affiche sous le titre.
Future<Currency?> showCurrencySheet(
  BuildContext context, {
  required String title,
  required Currency selected,
  String? note,
}) => showModalBottomSheet<Currency>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) =>
      _CurrencySheet(title: title, selected: selected, note: note),
);

class _CurrencySheet extends StatelessWidget {
  const _CurrencySheet({
    required this.title,
    required this.selected,
    this.note,
  });

  final String title;
  final Currency selected;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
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
                child: Text(title, style: theme.textTheme.titleLarge),
              ),
            ),
            if (note case final note?)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(note, style: theme.textTheme.bodyMedium),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final currency in Currency.all)
                    ListTile(
                      key: Key('currency:${currency.code}'),
                      selected: currency == selected,
                      leading: SizedBox(
                        width: 48,
                        child: Text(
                          currencySymbol(currency, locale),
                          style: theme.textTheme.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      title: Text(l10n.currencyName(currency.code)),
                      subtitle: Text(currency.code),
                      trailing: currency == selected
                          ? const Icon(Icons.check)
                          : null,
                      onTap: () => Navigator.of(context).pop(currency),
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
