import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/format/date_format.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/money/money.dart';
import '../../transactions/domain/transaction_filter.dart';
import '../data/month_summary.dart';
import '../data/monthly_trend.dart';

/// Carte de l'évolution sur 6 mois, masquée sans transaction dans la
/// devise par défaut, pendant le chargement ou en erreur (D7 de la phase
/// 3.4). Toucher un mois le choisit pour tout l'Accueil (D5).
class MonthlyTrendSection extends ConsumerWidget {
  const MonthlyTrendSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(monthlyTrendProvider)) {
        AsyncData(:final value) when !value.isEmpty => MonthlyTrendCard(
          value,
          onMonthTap: ref.read(dashboardMonthProvider.notifier).select,
        ),
        _ => const SizedBox.shrink(),
      };
}

/// Revenus et dépenses de 6 mois en barres groupées (D2, D3 et D6 de la
/// phase 3.4).
class MonthlyTrendCard extends StatelessWidget {
  const MonthlyTrendCard(this.trend, {required this.onMonthTap, super.key});

  final MonthlyTrend trend;
  final ValueChanged<YearMonth> onMonthTap;

  static const _chartHeight = 160.0;
  static const _axisWidth = 44.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final incomeColor = AppColors.of(context).income;
    final expenseColor = theme.colorScheme.onSurfaceVariant;
    final scale = AxisScale.of(trend.max);

    String monthName(YearMonth month) =>
        AppDateFormat.month(context, month.firstDay.toDateTime());
    final description = [
      for (final m in trend.months)
        l10n.trendMonthSemantics(
          monthName(m.month),
          m.income.format(locale),
          m.expense.format(locale),
        ),
    ].join(' ; ');

    final chart = BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        minY: 0,
        maxY: scale.maxY,
        barTouchData: BarTouchData(enabled: false),
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: scale.interval,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: theme.colorScheme.outlineVariant, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          bottomTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: _axisWidth,
              interval: scale.interval,
              getTitlesWidget: (value, meta) => SideTitleWidget(
                meta: meta,
                child: SizedBox(
                  width: _axisWidth - 8,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      NumberFormat.compact(locale: locale).format(value),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        barGroups: [
          for (final (i, m) in trend.months.indexed)
            BarChartGroupData(
              x: i,
              barsSpace: 3,
              barRods: [
                for (final (amount, color) in [
                  (m.income, incomeColor),
                  (m.expense, expenseColor),
                ])
                  BarChartRodData(
                    toY: AxisScale.major(amount),
                    color: color,
                    width: 8,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(2),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );

    return Card(
      key: const Key('monthlyTrend'),
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 12),
              child: Text(l10n.trendTitle, style: theme.textTheme.titleMedium),
            ),
            Semantics(
              key: const Key('monthlyTrendChart'),
              container: true,
              label: description,
              child: Stack(
                children: [
                  ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(height: _chartHeight, child: chart),
                        const SizedBox(height: 4),
                        // Mois sous les groupes (les colonnes égales
                        // tombent sur l'alignement spaceAround).
                        Padding(
                          padding: const EdgeInsets.only(left: _axisWidth),
                          child: Row(
                            children: [
                              for (final (i, m) in trend.months.indexed)
                                Expanded(
                                  child: Text(
                                    DateFormat.MMM(locale)
                                        .format(m.month.firstDay.toDateTime()),
                                    key: Key('trendLabel:${m.month}'),
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.clip,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      // Mois choisi : le dernier (D2).
                                      fontWeight: i == trend.months.length - 1
                                          ? FontWeight.w700
                                          : null,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Zones de toucher, une par mois (D5).
                  Positioned.fill(
                    left: _axisWidth,
                    child: Row(
                      children: [
                        for (final m in trend.months)
                          Expanded(
                            child: Semantics(
                              button: true,
                              label: l10n.trendSelectMonth(monthName(m.month)),
                              child: InkWell(
                                key: Key('trendMonth:${m.month}'),
                                onTap: () => onMonthTap(m.month),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              children: [
                _LegendItem(color: incomeColor, label: l10n.summaryIncome),
                _LegendItem(color: expenseColor, label: l10n.summaryExpense),
              ],
            ),
            if (trend.otherCurrencies.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 8, top: 8),
                child: Text(
                  l10n.trendOtherCurrencies(
                    trend.otherCurrencies.map((c) => c.code).join(', '),
                  ),
                  key: const Key('trendOtherCurrencies'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Échelle de l'axe vertical en unités principales (D3 de la phase 3.4) :
/// un pas « rond » (1, 2, 2,5 ou 5 × 10ⁿ) pour environ 4 graduations.
/// Géométrie seulement : les totaux restent en entiers.
final class AxisScale {
  const AxisScale(this.interval, this.maxY);

  factory AxisScale.of(Money max) {
    final top = math.max(major(max), 1.0);
    final raw = top / 4;
    final magnitude = math
        .pow(10, (math.log(raw) / math.ln10).floor())
        .toDouble();
    final interval = [
      1.0,
      2.0,
      2.5,
      5.0,
      10.0,
    ].map((step) => step * magnitude).firstWhere((step) => step >= raw);
    return AxisScale(interval, (top / interval).ceil() * interval);
  }

  final double interval;
  final double maxY;

  /// Montant en unités principales, pour la géométrie.
  static double major(Money amount) =>
      amount.minorUnits / amount.currency.minorPerMajor;
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
