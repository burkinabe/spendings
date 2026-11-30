import 'package:uuid/uuid.dart';

import '../domain/category.dart';

/// Espace de noms UUID v5 propre à l'application. Ne jamais le changer :
/// les IDs des catégories par défaut en dépendent sur tous les appareils.
const _namespace = '7c3a1f5e-2b4d-4c8e-9f60-1a2b3c4d5e6f';

/// Date des lignes pré-remplies : toute modification réelle est plus récente
/// et l'emporte à la synchronisation (*last-writer-wins*).
final seedUpdatedAt = DateTime.utc(2000);

/// `deviceId` des lignes pré-remplies.
const seedDeviceId = 'seed';

/// UUID déterministe (v5) dérivé de [name] dans l'espace de noms de l'app.
String appUuid(String name) => const Uuid().v5(_namespace, name);

/// UUID déterministe d'une catégorie par défaut, identique sur tout appareil.
String defaultCategoryId(String key) => appUuid('category:$key');

/// Clé de la catégorie « Frais Mobile Money » (étape 4.1).
const mobileMoneyFeesKey = 'mobile_money_fees';

/// Clé de la catégorie « Autres dépenses ».
const otherExpenseKey = 'other_expense';

/// Catégories créées au premier lancement. Ne pas changer une clé existante.
final List<Category> defaultCategories = List.unmodifiable(
  [
    // Dépenses
    ('food', CategoryType.expense, 'restaurant', 0xFFE65100),
    ('transport', CategoryType.expense, 'bus', 0xFF1565C0),
    ('housing', CategoryType.expense, 'home', 0xFF6D4C41),
    ('utilities', CategoryType.expense, 'bolt', 0xFF00838F),
    ('phone_internet', CategoryType.expense, 'phone', 0xFF5E35B1),
    ('health', CategoryType.expense, 'health', 0xFFC62828),
    ('education', CategoryType.expense, 'school', 0xFF283593),
    ('shopping', CategoryType.expense, 'shopping', 0xFFAD1457),
    ('leisure', CategoryType.expense, 'leisure', 0xFF2E7D32),
    ('family_gifts', CategoryType.expense, 'family', 0xFF8E24AA),
    (otherExpenseKey, CategoryType.expense, 'other', 0xFF546E7A),
    // Revenus
    ('salary', CategoryType.income, 'salary', 0xFF2E7D32),
    ('business', CategoryType.income, 'business', 0xFF00695C),
    ('gift_received', CategoryType.income, 'gift', 0xFFC2185B),
    ('other_income', CategoryType.income, 'other', 0xFF546E7A),
    // Ajoutée à l'étape 4.1, en fin de liste pour ne changer l'ordre
    // d'aucune catégorie existante.
    (mobileMoneyFeesKey, CategoryType.expense, 'wallet', 0xFFF57C00),
  ].indexed.map(
    (entry) => Category(
      id: defaultCategoryId(entry.$2.$1),
      key: entry.$2.$1,
      type: entry.$2.$2,
      icon: entry.$2.$3,
      color: entry.$2.$4,
      sortOrder: entry.$1,
    ),
  ),
);
