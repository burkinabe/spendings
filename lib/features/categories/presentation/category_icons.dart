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
    // Ajoutées à l'étape 1.7.
    'groceries': Icons.local_grocery_store,
    'coffee': Icons.local_cafe,
    'fuel': Icons.local_gas_station,
    'car': Icons.directions_car,
    'motorcycle': Icons.two_wheeler,
    'travel': Icons.flight,
    'water': Icons.water_drop,
    'clothes': Icons.checkroom,
    'beauty': Icons.content_cut,
    'baby': Icons.child_friendly,
    'pets': Icons.pets,
    'sport': Icons.sports_soccer,
    'tv': Icons.tv,
    'tools': Icons.build,
    'farm': Icons.agriculture,
    'church': Icons.church,
    'mosque': Icons.mosque,
    'savings': Icons.savings,
    'bank': Icons.account_balance,
    'transfer': Icons.swap_horiz,
    // Ajoutée à l'étape 4.1 (« Frais Mobile Money »).
    'wallet': Icons.account_balance_wallet,
  };

  /// Icône du nom donné, ou [fallback] s'il est inconnu.
  static IconData resolve(String name) => all[name] ?? fallback;
}

/// Palette fixe des couleurs de catégorie (D9 de la phase 1.7) : toutes
/// lisibles avec une icône blanche (contraste ≥ 3:1).
abstract final class CategoryColors {
  static const List<int> palette = [
    0xFFC62828, // rouge
    0xFFAD1457, // rose
    0xFF6A1B9A, // violet
    0xFF283593, // indigo
    0xFF1565C0, // bleu
    0xFF00838F, // cyan
    0xFF00695C, // sarcelle
    0xFF2E7D32, // vert
    0xFFE65100, // orange
    0xFF6D4C41, // brun
    0xFF8E24AA, // pourpre
    0xFF546E7A, // gris bleu
  ];

  /// Choix proposés : la palette, précédée de [current] s'il n'en fait pas
  /// partie (couleur venue d'une autre version ou d'un autre appareil).
  static List<int> choicesFor(int? current) => [
    if (current != null && !palette.contains(current)) current,
    ...palette,
  ];
}
