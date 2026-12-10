import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/money/money.dart';
import '../../../data/database/app_database.dart';
import '../../../data/database/database_providers.dart';
import '../../debts/domain/debt_arrangement.dart';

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

  static const debtsShowSettledKey = 'debts_show_settled';
  static const debtsSortKey = 'debts_sort';

  /// Dettes soldées affichées dans les listes, en direct ; `false` si le
  /// réglage est absent ou illisible (D1 et D5 de la phase 2.8).
  Stream<bool> watchDebtsShowSettled() =>
      _db.watchMeta(debtsShowSettledKey).map((v) => v == 'true').distinct();

  Future<void> setDebtsShowSettled(bool show) =>
      _db.writeMeta(debtsShowSettledKey, show ? 'true' : 'false');

  /// Tri des listes de dettes, en direct ; « Plus récentes » si le réglage
  /// est absent ou inconnu (D3 et D5 de la phase 2.8).
  Stream<DebtSort> watchDebtsSort() => _db
      .watchMeta(debtsSortKey)
      .map((v) => DebtSort.fromStored(v) ?? DebtSort.recent)
      .distinct();

  Future<void> setDebtsSort(DebtSort sort) =>
      _db.writeMeta(debtsSortKey, sort.storedName);

  static const mobileMoneySmsEnabledKey = 'mobile_money_sms_enabled';

  /// Lecture des SMS Mobile Money activée par l'utilisateur, en direct ;
  /// `false` si le réglage est absent ou illisible (D4 et D7 de la
  /// phase 4.6). Ne dit rien de la permission Android : voir
  /// `mobileMoneySmsStateProvider`.
  Stream<bool> watchMobileMoneySmsEnabled() => _db
      .watchMeta(mobileMoneySmsEnabledKey)
      .map((v) => v == 'true')
      .distinct();

  Future<void> setMobileMoneySmsEnabled(bool enabled) =>
      _db.writeMeta(mobileMoneySmsEnabledKey, enabled ? 'true' : 'false');

  static const dueRemindersEnabledKey = 'due_reminders_enabled';

  /// Rappels d'échéance activés (D3 de l'étape 7.2), propres à l'appareil ;
  /// `false` si le réglage est absent ou illisible.
  Future<bool> dueRemindersEnabled() async =>
      await _db.readMeta(dueRemindersEnabledKey) == 'true';

  Stream<bool> watchDueRemindersEnabled() =>
      _db.watchMeta(dueRemindersEnabledKey).map((v) => v == 'true').distinct();

  Future<void> setDueRemindersEnabled(bool enabled) =>
      _db.writeMeta(dueRemindersEnabledKey, enabled ? 'true' : 'false');

  static const appLockEnabledKey = 'app_lock_enabled';

  /// Verrouillage de l'app activé (D1 de l'étape 7.5), propre à
  /// l'appareil : `app_meta` n'est jamais exporté dans le snapshot ;
  /// `false` si le réglage est absent ou illisible.
  Future<bool> appLockEnabled() async =>
      await _db.readMeta(appLockEnabledKey) == 'true';

  Stream<bool> watchAppLockEnabled() =>
      _db.watchMeta(appLockEnabledKey).map((v) => v == 'true').distinct();

  Future<void> setAppLockEnabled(bool enabled) =>
      _db.writeMeta(appLockEnabledKey, enabled ? 'true' : 'false');

  static const googleAccountHintKey = 'google_account_was_connected';

  /// Un compte Google a déjà été connecté sur cet appareil (et pas
  /// déconnecté depuis). Sert seulement à décider si la reconnexion
  /// silencieuse a lieu : sur Android, elle peut afficher le sélecteur de
  /// compte, qu'on ne montre jamais à qui ne s'est jamais connecté (étape
  /// 5.3). Aucune donnée de compte n'est stockée.
  Future<bool> googleAccountWasConnected() async =>
      await _db.readMeta(googleAccountHintKey) == 'true';

  Future<void> setGoogleAccountWasConnected(bool connected) =>
      _db.writeMeta(googleAccountHintKey, connected ? 'true' : 'false');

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

/// Dettes soldées affichées dans les listes (phase 2.8), en direct.
final debtsShowSettledProvider = StreamProvider<bool>(
  (ref) => ref.watch(settingsRepositoryProvider).watchDebtsShowSettled(),
);

/// Tri des listes de dettes (phase 2.8), en direct.
final debtsSortProvider = StreamProvider<DebtSort>(
  (ref) => ref.watch(settingsRepositoryProvider).watchDebtsSort(),
);
