import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/l10n/l10n.dart';
import '../data/category_repository.dart';
import '../domain/category.dart';
import 'category_form_screen.dart';
import 'category_icons.dart';

/// Catégories par type, puis archivées ; « + » pour créer, toucher une ligne
/// pour modifier (D5 de la phase 1.7).
class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final archived = ref.watch(archivedCategoriesProvider).value ?? const [];
    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.categoriesTitle)),
        floatingActionButton: FloatingActionButton(
          tooltip: l10n.categoriesAdd,
          onPressed: () => _open(AppRoutes.newCategory),
          child: const Icon(Icons.add),
        ),
        body: CustomScrollView(
          slivers: [
            _Section(
              title: l10n.categoriesExpenses,
              type: CategoryType.expense,
              onOpen: _edit,
            ),
            _Section(
              title: l10n.categoriesIncome,
              type: CategoryType.income,
              onOpen: _edit,
            ),
            if (archived.isNotEmpty)
              SliverMainAxisGroup(
                slivers: [
                  SliverToBoxAdapter(
                    child: _SectionHeader(l10n.categoriesArchived),
                  ),
                  SliverList.list(
                    children: [
                      for (final category in archived)
                        CategoryTile(
                          category,
                          onTap: () => _edit(category),
                          trailing: TextButton(
                            onPressed: () => _restore(category),
                            child: Text(l10n.categoriesRestore),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            // Laisse le bouton « + » sous la dernière ligne.
            const SliverPadding(padding: EdgeInsets.only(bottom: 88)),
          ],
        ),
      ),
    );
  }

  void _edit(Category category) => _open(AppRoutes.editCategory(category.id));

  Future<void> _open(String location) async {
    final result = await context.push<CategoryFormResult>(location);
    if (!mounted) return;
    final l10n = context.l10n;
    switch (result) {
      case CategoryCreated():
        _show(l10n.categoriesCreated);
      case CategoryUpdated():
        _show(l10n.categoriesUpdated);
      case CategoryArchived(:final id, :final name):
        _showArchived(id, name);
      case CategoryRestored(:final name):
        _show(l10n.categoriesRestoredMessage(name));
      case CategoryGone():
        _show(l10n.categoriesGone);
      case null:
        break;
    }
  }

  Future<void> _restore(Category category) async {
    final name = category.displayName(context.l10n);
    final restored = await ref
        .read(categoryRepositoryProvider)
        .restore(category.id);
    if (!mounted) return;
    _show(
      restored
          ? context.l10n.categoriesRestoredMessage(name)
          : context.l10n.categoriesGone,
    );
  }

  void _show(String message) {
    _messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// « « X » archivée » avec « Annuler » pendant 5 s (D11).
  void _showArchived(String id, String name) {
    final l10n = context.l10n;
    _messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.categoriesArchivedMessage(name)),
          duration: const Duration(seconds: 5),
          persist: false,
          action: SnackBarAction(
            label: l10n.categoriesUndo,
            onPressed: () => ref.read(categoryRepositoryProvider).restore(id),
          ),
        ),
      );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

class _Section extends ConsumerWidget {
  const _Section({
    required this.title,
    required this.type,
    required this.onOpen,
  });

  final String title;
  final CategoryType type;
  final ValueChanged<Category> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesByTypeProvider(type));
    final theme = Theme.of(context);

    final Widget content = switch (categories) {
      AsyncData(:final value) => SliverList.list(
        children: [
          for (final category in value)
            CategoryTile(category, onTap: () => onOpen(category)),
        ],
      ),
      AsyncError() => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            context.l10n.categoriesLoadError,
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ),
      ),
      _ => const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
      ),
    };

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(child: _SectionHeader(title)),
        content,
      ],
    );
  }
}

/// Ligne d'une catégorie : pastille de couleur avec icône, puis nom. Une
/// catégorie archivée est grisée, avec la mention « archivée ».
class CategoryTile extends StatelessWidget {
  const CategoryTile(this.category, {super.key, this.onTap, this.trailing});

  final Category category;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final avatar = CircleAvatar(
      backgroundColor: Color(category.color),
      foregroundColor: Colors.white,
      child: Icon(CategoryIcons.resolve(category.icon), size: 20),
    );
    return ListTile(
      leading: category.isArchived
          ? Opacity(opacity: 0.5, child: avatar)
          : avatar,
      title: Text(category.displayName(l10n)),
      subtitle: category.isArchived ? Text(l10n.categoryArchivedLabel) : null,
      trailing: trailing,
      onTap: onTap,
    );
  }
}
