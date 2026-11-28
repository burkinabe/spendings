import 'package:material_ui/material_ui.dart';

/// Registre des icônes de catégories : nom symbolique stocké → [IconData].
///
/// La base stocke le nom, jamais le code point, pour rester indépendante de
/// la police d'icônes. Ne pas renommer une clé existante : ajouter plutôt.
abstract final class CategoryIcons {
  static const fallback = Icons.label_outline;

  static const Map<String, IconData> all = {
    'restaurant': Icons.restaurant,
    'bus': Icons.directions_bus,
    'home': Icons.home,
    'bolt': Icons.bolt,
    'phone': Icons.smartphone,
    'health': Icons.local_hospital,
    'school': Icons.school,
    'shopping': Icons.shopping_bag,
    'leisure': Icons.celebration,
    'family': Icons.family_restroom,
    'other': Icons.more_horiz,
    'salary': Icons.payments,
    'business': Icons.storefront,
    'gift': Icons.card_giftcard,
  };

  /// Icône du nom donné, ou [fallback] s'il est inconnu.
  static IconData resolve(String name) => all[name] ?? fallback;
}
