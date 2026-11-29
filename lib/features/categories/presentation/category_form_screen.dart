import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/empty_state.dart';
import '../data/category_repository.dart';
import '../domain/category.dart';
import 'category_icons.dart';

/// Résultat du formulaire, affiché par l'écran des catégories (D11 et D12
/// de la phase 1.7). Fermer sans résultat (retour, ou aucun changement)
/// n'affiche rien.
sealed class CategoryFormResult {
  const CategoryFormResult();
}

final class CategoryCreated extends CategoryFormResult {
  const CategoryCreated();
}

final class CategoryUpdated extends CategoryFormResult {
  const CategoryUpdated();
}

/// La catégorie [id], affichée sous [name], a été archivée : « Annuler »
/// possible.
final class CategoryArchived extends CategoryFormResult {
  const CategoryArchived(this.id, this.name);

  final String id;
  final String name;
}

/// La catégorie [name] a été restaurée depuis son formulaire.
final class CategoryRestored extends CategoryFormResult {
  const CategoryRestored(this.name);

  final String name;
}

/// La catégorie modifiée n'existe plus.
final class CategoryGone extends CategoryFormResult {
  const CategoryGone();
}

enum _NameError { required, taken }

/// Écran plein de création ou de modification d'une catégorie : nom, type
/// (seulement à la création), icône, couleur, avec un aperçu (D6).
///
/// Se ferme avec un [CategoryFormResult], ou sans résultat.
class CategoryFormScreen extends ConsumerStatefulWidget {
  const CategoryFormScreen({
    super.key,
    this.initialType = CategoryType.expense,
    this.categoryId,
  });

  final CategoryType initialType;

  /// Catégorie à modifier ; `null` pour une création.
  final String? categoryId;

  @override
  ConsumerState<CategoryFormScreen> createState() => _CategoryFormScreenState();
}

class _CategoryFormScreenState extends ConsumerState<CategoryFormScreen> {
  final _nameController = TextEditingController();

  late CategoryType _type = widget.initialType;
  String _icon = 'other';
  int _color = CategoryColors.palette.first;
  _NameError? _nameError;
  bool _saving = false;

  /// Catégorie modifiée, telle que chargée.
  Category? _original;

  /// La catégorie à modifier n'existe pas ou plus à l'ouverture (D12).
  bool _gone = false;

  bool get _editing => widget.categoryId != null;

  bool get _loading => _editing && _original == null && !_gone;

  @override
  void initState() {
    super.initState();
    if (widget.categoryId case final id?) _load(id);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _load(String id) async {
    final category = await ref.read(categoryRepositoryProvider).findById(id);
    if (!mounted) return;
    if (category == null) {
      setState(() => _gone = true);
      return;
    }
    setState(() {
      _original = category;
      _type = category.type;
      _icon = category.icon;
      _color = category.color;
      _nameController.text = category.displayName(context.l10n);
    });
  }

  /// Nom à stocker : `null` si c'est le nom traduit d'origine d'une
  /// catégorie par défaut, pour qu'il suive la langue (D8).
  String? _storedName(String name) {
    final key = _original?.key;
    if (key != null && name == context.l10n.categoryDefaultName(key)) {
      return null;
    }
    return name;
  }

  Future<void> _save() async {
    if (_saving) return;
    final l10n = context.l10n;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = _NameError.required);
      return;
    }
    final original = _original;
    final storedName = _storedName(name);
    if (original != null &&
        original.name == storedName &&
        original.icon == _icon &&
        original.color == _color) {
      // Aucun changement : rien n'est écrit (D12).
      context.pop();
      return;
    }

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final repository = ref.read(categoryRepositoryProvider);
    final CategoryFormResult result;
    try {
      final taken = await repository.isNameTaken(
        name,
        _type,
        nameOf: (category) => category.displayName(l10n),
        exceptId: original?.id,
      );
      if (taken) {
        if (!mounted) return;
        setState(() {
          _saving = false;
          _nameError = _NameError.taken;
        });
        return;
      }
      if (original == null) {
        await repository.create(
          name: name,
          type: _type,
          icon: _icon,
          color: _color,
        );
        result = const CategoryCreated();
      } else {
        final updated = await repository.update(
          id: original.id,
          name: storedName,
          icon: _icon,
          color: _color,
        );
        result = updated ? const CategoryUpdated() : const CategoryGone();
      }
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.categoryFormSaveError)),
      );
      return;
    }
    if (!mounted) return;
    context.pop(result);
  }

  /// Archive (ou restaure) la catégorie, sans confirmation : l'écran des
  /// catégories propose « Annuler » (D11). Les changements non enregistrés
  /// sont abandonnés.
  Future<void> _toggleArchive() async {
    final original = _original;
    if (_saving || original == null) return;
    setState(() => _saving = true);
    final repository = ref.read(categoryRepositoryProvider);
    final name = original.displayName(context.l10n);
    final CategoryFormResult result;
    if (original.isArchived) {
      result = await repository.restore(original.id)
          ? CategoryRestored(name)
          : const CategoryGone();
    } else {
      result = await repository.archive(original.id)
          ? CategoryArchived(original.id, name)
          : const CategoryGone();
    }
    if (!mounted) return;
    context.pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final busy = _saving || _loading || _gone;
    final archived = _original?.isArchived ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _editing ? l10n.categoryFormEditTitle : l10n.categoryFormNewTitle,
        ),
        actions: [
          if (_editing && !_gone)
            IconButton(
              tooltip: archived
                  ? l10n.categoriesRestore
                  : l10n.categoryFormArchive,
              onPressed: busy ? null : _toggleArchive,
              icon: Icon(
                archived ? Icons.unarchive_outlined : Icons.archive_outlined,
              ),
            ),
          if (!_gone)
            TextButton(
              onPressed: busy ? null : _save,
              child: Text(l10n.categoryFormSave),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: _gone
          ? EmptyState(
              icon: Icons.search_off_outlined,
              message: l10n.categoriesGone,
            )
          : _loading
          ? const Center(child: CircularProgressIndicator())
          : _buildForm(context),
    );
  }

  Widget _buildForm(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);

    Widget header(String text) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        if (_original?.isArchived ?? false)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Card(
              color: theme.colorScheme.surfaceContainerHighest,
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.archive_outlined),
                title: Text(l10n.categoryFormArchivedNotice),
              ),
            ),
          ),
        _Preview(icon: _icon, color: _color, name: _nameController.text.trim()),
        const SizedBox(height: 16),
        SegmentedButton<CategoryType>(
          key: const Key('categoryTypeSelector'),
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: CategoryType.expense,
              icon: const Icon(Icons.remove),
              label: Text(l10n.transactionFormTypeExpense),
            ),
            ButtonSegment(
              value: CategoryType.income,
              icon: const Icon(Icons.add),
              label: Text(l10n.transactionFormTypeIncome),
            ),
          ],
          selected: {_type},
          // Le type est fixé après la création (D6).
          onSelectionChanged: _editing
              ? null
              : (selection) => setState(() {
                  _type = selection.single;
                  if (_nameError == _NameError.taken) _nameError = null;
                }),
        ),
        if (_editing)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 12),
            child: Text(
              l10n.categoryFormTypeFixed,
              style: theme.textTheme.bodySmall,
            ),
          ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('categoryNameField'),
          controller: _nameController,
          autofocus: !_editing,
          maxLength: Category.maxNameLength,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: l10n.categoryFormName,
            errorText: switch (_nameError) {
              _NameError.required => l10n.categoryFormNameRequired,
              _NameError.taken => l10n.categoryFormNameTaken,
              null => null,
            },
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() => _nameError = null),
          onSubmitted: (_) => _save(),
        ),
        header(l10n.categoryFormIcon),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: name, value: icon)
                in CategoryIcons.all.entries)
              _Swatch(
                key: Key('icon:$name'),
                selected: name == _icon,
                color: name == _icon
                    ? Color(_color)
                    : theme.colorScheme.surfaceContainerHighest,
                onTap: () => setState(() => _icon = name),
                child: Icon(
                  icon,
                  color: name == _icon
                      ? Colors.white
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        header(l10n.categoryFormColor),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final color in CategoryColors.choicesFor(_original?.color))
              _Swatch(
                key: Key('color:${color.toRadixString(16)}'),
                selected: color == _color,
                color: Color(color),
                onTap: () => setState(() => _color = color),
                child: color == _color
                    ? const Icon(Icons.check, color: Colors.white)
                    : null,
              ),
          ],
        ),
      ],
    );
  }
}

/// Aperçu de la pastille et du nom (D6).
class _Preview extends StatelessWidget {
  const _Preview({required this.icon, required this.color, required this.name});

  final String icon;
  final int color;
  final String name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ExcludeSemantics(
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: Color(color),
            foregroundColor: Colors.white,
            child: Icon(CategoryIcons.resolve(icon), size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              name.isEmpty ? context.l10n.categoryFormName : name,
              style: theme.textTheme.titleLarge?.copyWith(
                color: name.isEmpty ? theme.colorScheme.onSurfaceVariant : null,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Pastille ronde à choisir (icône ou couleur).
class _Swatch extends StatelessWidget {
  const _Swatch({
    super.key,
    required this.selected,
    required this.color,
    required this.onTap,
    this.child,
  });

  final bool selected;
  final Color color;
  final VoidCallback onTap;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: selected ? Border.all(color: outline, width: 3) : null,
          ),
          alignment: Alignment.center,
          child: child,
        ),
      ),
    );
  }
}
