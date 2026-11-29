import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/money/money.dart';
import '../../../data/database/app_database.dart';
import '../../../data/database/database_providers.dart';

/// Réglages de l'application, propres à l'appareil (table `app_meta`, D1 et
/// D2 de la phase 1.8).
class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  static const defaultCurrencyKey = 'default_currency';

  /// Devise utilisée quand aucun réglage valide n'existe (D3).
  static const fallbackCurrency = Currency.xof;

  /// Devise par défaut des nouvelles saisies, en direct ; XOF si le réglage
  /// est absent ou illisible.
  Stream<Currency> watchDefaultCurrency() =>
      _db.watchMeta(defaultCurrencyKey).map(parseCurrency).distinct();

  Future<void> setDefaultCurrency(Currency currency) =>
      _db.writeMeta(defaultCurrencyKey, currency.code);

  /// Devise du code [code], ou [fallbackCurrency] s'il est absent ou inconnu.
  static Currency parseCurrency(String? code) {
    if (code == null) return fallbackCurrency;
    try {
      return Currency.fromCode(code);
    } on ArgumentError {
      return fallbackCurrency;
    }
  }
}

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(appDatabaseProvider)),
);

/// Devise par défaut des nouvelles saisies, mise à jour en direct.
final defaultCurrencyProvider = StreamProvider<Currency>(
  (ref) => ref.watch(settingsRepositoryProvider).watchDefaultCurrency(),
);
