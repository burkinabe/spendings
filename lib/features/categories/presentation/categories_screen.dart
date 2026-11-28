import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../data/category_repository.dart';
import '../domain/category.dart';
import 'category_icons.dart';

/// Liste en lecture seule des catégories, par type (étape 1.1).
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.categoriesTitle)),
      body: CustomScrollView(
        slivers: [
          _Section(title: l10n.categoriesExpenses, type: CategoryType.expense),
          _Section(title: l10n.categoriesIncome, type: CategoryType.income),
          const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
        ],
      ),
    );
  }
}

class _Section extends ConsumerWidget {
  const _Section({required this.title, required this.type});

  final String title;
  final CategoryType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesByTypeProvider(type));
    final theme = Theme.of(context);

    final Widget content = switch (categories) {
      AsyncData(:final value) => SliverList.list(
        children: [for (final category in value) CategoryTile(category)],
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
        SliverToBoxAdapter(
          child: Padding(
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
          ),
        ),
        content,
      ],
    );
  }
}

/// Ligne d'une catégorie : pastille de couleur avec icône, puis nom.
class CategoryTile extends StatelessWidget {
  const CategoryTile(this.category, {super.key});

  final Category category;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: Color(category.color),
        foregroundColor: Colors.white,
        child: Icon(CategoryIcons.resolve(category.icon), size: 20),
      ),
      title: Text(category.displayName(context.l10n)),
    );
  }
}
