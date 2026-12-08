import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../data/chart_providers.dart';

/// Une puce par devise présente, au-dessus des deux graphiques ; masquée
/// avec moins de 2 devises (D1 et D2 de l'étape 7.4). Le choix reste en
/// mémoire : jamais enregistré.
class ChartCurrencySelector extends ConsumerWidget {
  const ChartCurrencySelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currencies = ref.watch(chartCurrenciesProvider);
    if (currencies.length < 2) return const SizedBox.shrink();
    final selected = ref.watch(effectiveChartCurrencyProvider);

    return Semantics(
      container: true,
      label: context.l10n.chartCurrencySelectorLabel,
      child: Padding(
        key: const Key('chartCurrencySelector'),
        padding: const EdgeInsets.only(bottom: 8),
        child: Wrap(
          spacing: 8,
          children: [
            for (final currency in currencies)
              ChoiceChip(
                key: Key('chartCurrency-${currency.code}'),
                label: Text(currency.code),
                selected: currency == selected,
                onSelected: (_) =>
                    ref.read(chartCurrencyProvider.notifier).select(currency),
              ),
          ],
        ),
      ),
    );
  }
}
