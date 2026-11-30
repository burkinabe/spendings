import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../categories/presentation/category_icons.dart';
import '../data/category_breakdown.dart';

/// Carte du graphique par catégorie, masquée sans dépense dans la devise
/// par défaut, pendant le chargement ou en erreur (D8 de la phase 3.3).
class CategoryChartSection extends ConsumerWidget {
  const CategoryChartSection({required this.onSliceTap, super.key});

  /// Ligne touchée : ses catégories (D7).
  final ValueChanged<BreakdownSlice> onSliceTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(categoryBreakdownProvider)) {
        AsyncData(:final value) when !value.isEmpty => CategoryChartCard(
          value,
          onSliceTap: onSliceTap,
        ),
        _ => const SizedBox.shrink(),
      };
}

/// Anneau des dépenses du mois par catégorie, total au centre, et légende
/// (D2, D4 à D6 de la phase 3.3).
class CategoryChartCard extends StatelessWidget {
  const CategoryChartCard(
    this.breakdown, {
    required this.onSliceTap,
    super.key,
  });

  final CategoryBreakdown breakdown;
  final ValueChanged<BreakdownSlice> onSliceTap;

  static const _centerRadius = 56.0;
  static const _ringWidth = 28.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final total = breakdown.total.format(locale);

    return Card(
      key: const Key('categoryChart'),
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              l10n.categoryChartTitle,
              style: theme.textTheme.titleMedium,
            ),
          ),
          Semantics(
            container: true,
            label: l10n.categoryChartSemantics(total),
            child: ExcludeSemantics(
              child: SizedBox(
                height: 2 * (_centerRadius + _ringWidth) + 8,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        centerSpaceRadius: _centerRadius,
                        sectionsSpace: 2,
                        startDegreeOffset: -90,
                        pieTouchData: PieTouchData(enabled: false),
                        sections: [
                          for (final slice in breakdown.slices)
                            PieChartSectionData(
                              value: slice.amount.minorUnits.toDouble(),
                              color: sliceColor(context, slice),
                              radius: _ringWidth,
                              showTitle: false,
                            ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 2 * _centerRadius - 16,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          total,
                          key: const Key('categoryChartTotal'),
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final slice in breakdown.slices)
            _SliceRow(slice, onTap: () => onSliceTap(slice)),
          if (breakdown.otherCurrencies.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Text(
                l10n.categoryChartOtherCurrencies(
                  breakdown.otherCurrencies.map((c) => c.code).join(', '),
                ),
                key: const Key('categoryOtherCurrencies'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

/// Couleur d'une part : celle de la catégorie, gris pour « Autres ».
Color sliceColor(BuildContext context, BreakdownSlice slice) =>
    switch (slice.category) {
      final category? => Color(category.color),
      null => Theme.of(context).colorScheme.outline,
    };

/// Clé d'une ligne : identifiant de la catégorie, ou `others`.
String sliceKey(BreakdownSlice slice) => slice.category?.id ?? 'others';

class _SliceRow extends StatelessWidget {
  const _SliceRow(this.slice, {required this.onTap});

  final BreakdownSlice slice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final name = switch (slice.category) {
      final category? => category.displayName(l10n),
      null => l10n.categoryChartOthers,
    };
    final percent = slice.isTiny
        ? l10n.categoryChartTiny
        : NumberFormat.percentPattern(locale).format(slice.percent / 100);
    final id = sliceKey(slice);

    return Semantics(
      button: true,
      label: l10n.categoryChartShow(name),
      child: InkWell(
        key: Key('categorySlice:$id'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: LayoutBuilder(
            builder: (context, constraints) => Row(
              spacing: 12,
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: sliceColor(context, slice),
                  foregroundColor: Colors.white,
                  child: Icon(switch (slice.category) {
                    final category? => CategoryIcons.resolve(category.icon),
                    null => Icons.more_horiz,
                  }, size: 18),
                ),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
                // Montant et pourcentage réduits seulement s'ils ne
                // tiennent pas (écrans étroits, très grands montants).
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * 0.55,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          slice.amount.format(locale),
                          key: Key('categoryAmount:$id'),
                          style: theme.textTheme.bodyLarge,
                        ),
                        Text(
                          percent,
                          key: Key('categoryPercent:$id'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
