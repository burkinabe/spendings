import '../../../l10n/app_localizations.dart';

/// Nature d'une catégorie : dépense ou rentrée d'argent.
///
/// Stockée en texte (`expense` / `income`) : ne pas renommer les valeurs.
enum CategoryType { expense, income }

/// Une catégorie de transactions (ex. « Alimentation », « Salaire »).
final class Category {
  const Category({
    required this.id,
    required this.type,
    required this.icon,
    required this.color,
    required this.sortOrder,
    this.key,
    this.name,
    this.archivedAt,
  }) : assert(key != null || name != null, 'Une catégorie doit avoir un nom');

  /// UUID ; déduit de [key] pour les catégories par défaut.
  final String id;

  /// Clé stable d'une catégorie par défaut (`food`…), `null` sinon.
  final String? key;

  /// Nom choisi par l'utilisateur ; `null` = nom traduit de [key].
  final String? name;

  final CategoryType type;

  /// Nom symbolique de l'icône (voir `CategoryIcons`).
  final String icon;

  /// Couleur ARGB 32 bits.
  final int color;

  final int sortOrder;

  /// Date d'archivage (UTC), `null` si la catégorie est active.
  final DateTime? archivedAt;

  bool get isDefault => key != null;

  /// Archivée : plus proposée à la saisie, mais gardée par ses transactions.
  bool get isArchived => archivedAt != null;

  /// Nom à afficher : celui de l'utilisateur, sinon la traduction de [key].
  String displayName(AppLocalizations l10n) =>
      name ?? l10n.categoryDefaultName(key!);

  /// Longueur maximale d'un nom (contrainte de la colonne `name`).
  static const maxNameLength = 50;
}
