import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/money/money.dart';

/// Solde net d'une personne : une phrase par devise, l'une sous l'autre, ou
/// « Quitte » si [balance] est vide (D4 de la phase 2.7).
///
/// « Te doit … » en vert (comme les créances des listes) ; « Tu lui dois … »
/// dans la couleur du texte (comme les dettes des listes) ; « Quitte » en
/// gris.
class PersonBalanceText extends StatelessWidget {
  const PersonBalanceText(this.balance, {super.key, this.style});

  /// Soldes signés par devise : positif, la personne me doit.
  final List<Money> balance;

  /// Style de base (taille) ; la couleur dépend du sens.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final base = style ?? theme.textTheme.bodyMedium;
    if (balance.isEmpty) {
      return Text(
        l10n.personBalanceSettled,
        style: base?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final amount in balance)
          Text(
            amount.isPositive
                ? l10n.personBalanceOwesMe(amount.format(locale))
                : l10n.personBalanceIOwe(amount.abs().format(locale)),
            style: base?.copyWith(
              color: amount.isPositive
                  ? AppColors.of(context).income
                  : theme.colorScheme.onSurface,
            ),
          ),
      ],
    );
  }
}
