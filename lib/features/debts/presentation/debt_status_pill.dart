import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/l10n.dart';
import '../domain/debt_status.dart';

/// Couleur du texte et de l'icône de la pastille [status] (D4 de la phase
/// 2.5) ; le fond en est une teinte légère ([pillBackground]).
Color statusColor(ThemeData theme, DebtStatus status) {
  final scheme = theme.colorScheme;
  final colors = theme.extension<AppColors>() ?? AppColors.light;
  return switch (status) {
    DebtStatus.ongoing => scheme.onSurfaceVariant,
    DebtStatus.partiallyRepaid => colors.partial,
    DebtStatus.settled => colors.income,
    DebtStatus.overdue => scheme.error,
  };
}

/// Fond de la pastille : la couleur du statut à 8 % sur la surface (à 12 %,
/// le vert des revenus passait sous 4,5:1 en thème clair).
Color pillBackground(Color foreground, Color surface) =>
    Color.alphaBlend(foreground.withValues(alpha: 0.08), surface);

/// Pastille de statut : icône et texte, jamais la couleur seule (D4).
class DebtStatusPill extends StatelessWidget {
  const DebtStatusPill(this.status, {super.key});

  final DebtStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final color = statusColor(theme, status);
    final (icon, label) = switch (status) {
      DebtStatus.ongoing => (Icons.schedule, l10n.debtStatusOngoing),
      DebtStatus.partiallyRepaid => (Icons.pie_chart, l10n.debtStatusPartial),
      DebtStatus.settled => (Icons.check_circle, l10n.debtStatusSettled),
      DebtStatus.overdue => (Icons.warning, l10n.debtStatusOverdue),
    };
    return Container(
      key: Key('status:${status.name}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: pillBackground(color, theme.colorScheme.surface),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(child: Icon(icon, size: 14, color: color)),
          const SizedBox(width: 4),
          // Écran étroit ou grand texte : le libellé passe à la ligne
          // plutôt que de déborder (360 dp, texte à 150 % et plus).
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
