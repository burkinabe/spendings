import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/l10n/l10n.dart';
import '../../account/presentation/google_account_tile.dart';
import '../../account/presentation/sync_tile.dart';
import '../../app_lock/presentation/app_lock_tile.dart';
import '../../export/presentation/csv_export_tile.dart';
import '../../mobile_money/presentation/mobile_money_sms_entry.dart';
import '../../reminders/presentation/due_reminders_tile.dart';
import '../../search/presentation/search_screen.dart';
import '../data/demo_data.dart';
import '../data/settings_repository.dart';
import 'currency_sheet.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navSettings),
        actions: const [SearchButton()],
      ),
      body: ListView(
        children: [
          const GoogleAccountTile(),
          const SyncTile(),
          ListTile(
            leading: const Icon(Icons.category_outlined),
            title: Text(l10n.settingsCategories),
            subtitle: Text(l10n.settingsCategoriesSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go(AppRoutes.categories),
          ),
          const _CurrencyTile(),
          const DueRemindersTile(),
          const AppLockTile(),
          const CsvExportTile(),
          const MobileMoneySmsTile(),
          const SmsHistoryImportTile(),
          if (ref.watch(isDebugBuildProvider)) const _DeveloperSection(),
        ],
      ),
    );
  }
}

/// Devise par défaut des nouvelles saisies (D5 de la phase 1.8).
class _CurrencyTile extends ConsumerWidget {
  const _CurrencyTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final currency =
        ref.watch(defaultCurrencyProvider).value ??
        SettingsRepository.fallbackCurrency;
    return ListTile(
      key: const Key('defaultCurrency'),
      leading: const Icon(Icons.payments_outlined),
      title: Text(l10n.settingsCurrency),
      subtitle: Text(currencyLabel(context, currency)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        final chosen = await showCurrencySheet(
          context,
          title: l10n.settingsCurrency,
          selected: currency,
          note: l10n.currencySheetNote,
        );
        if (chosen != null && chosen != currency) {
          await ref.read(settingsRepositoryProvider).setDefaultCurrency(chosen);
        }
      },
    );
  }
}

/// Outils de développement, visibles uniquement dans un build de débogage.
class _DeveloperSection extends ConsumerWidget {
  const _DeveloperSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Semantics(
            header: true,
            child: Text(
              l10n.settingsDevSection,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.auto_awesome_outlined),
          title: Text(l10n.settingsDemoGenerate),
          subtitle: Text(l10n.settingsDemoGenerateSubtitle),
          onTap: () async {
            final messenger = ScaffoldMessenger.of(context);
            final added = await ref.read(demoDataServiceProvider).generate();
            messenger.showSnackBar(
              SnackBar(content: Text(l10n.settingsDemoGenerated(added))),
            );
          },
        ),
        ListTile(
          leading: const Icon(Icons.delete_sweep_outlined),
          title: Text(l10n.settingsDemoDelete),
          onTap: () => _confirmDelete(context, ref),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.settingsDemoDeleteConfirmTitle),
        content: Text(l10n.settingsDemoDeleteConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false)) return;
    final deleted = await ref.read(demoDataServiceProvider).delete();
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.settingsDemoDeleted(deleted))),
    );
  }
}
