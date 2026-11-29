import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/l10n/l10n.dart';
import '../data/demo_data.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.navSettings)),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.category_outlined),
            title: Text(l10n.settingsCategories),
            subtitle: Text(l10n.settingsCategoriesSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go(AppRoutes.categories),
          ),
          if (ref.watch(isDebugBuildProvider)) const _DeveloperSection(),
        ],
      ),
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
