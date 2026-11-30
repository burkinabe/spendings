import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';

/// Petite étiquette « SMS » d'une transaction importée d'un SMS (D6 de la
/// phase 4.1).
class SmsBadge extends StatelessWidget {
  const SmsBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: l10n.transactionSmsImported,
      excludeSemantics: true,
      child: Container(
        key: const Key('smsBadge'),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: colors.secondaryContainer,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 3,
          children: [
            Icon(
              Icons.sms_outlined,
              size: 12,
              color: colors.onSecondaryContainer,
            ),
            Text(
              l10n.transactionSmsBadge,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: colors.onSecondaryContainer),
            ),
          ],
        ),
      ),
    );
  }
}
