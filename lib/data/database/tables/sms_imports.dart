import 'package:drift/drift.dart';

import '../../../features/mobile_money/domain/parsed_mobile_money_sms.dart';
import '../../../features/mobile_money/domain/sms_import.dart';

/// Opérations Mobile Money détectées dans les SMS (locale, **jamais
/// synchronisée** : pas de `SyncColumns`).
///
/// Voir `specs/2026-11-30-sms-imports/requirements.md`.
@DataClassName('SmsImportRow')
@TableIndex(
  name: 'sms_imports_status_occurred_at',
  columns: {#status, #occurredAt},
)
class SmsImports extends Table {
  TextColumn get id => text().withLength(min: 36, max: 36)();

  TextColumn get mobileOperator => textEnum<MobileMoneyOperator>()();

  /// Code pays ISO 3166-1 alpha-2 (`BF`).
  TextColumn get country => text().withLength(min: 2, max: 2)();

  TextColumn get kind => textEnum<MobileMoneyKind>()();

  TextColumn get direction => textEnum<MobileMoneyDirection>()();

  /// Montant positif en unités mineures.
  IntColumn get amountMinor =>
      integer()
      // ignore: recursive_getters
      .check(amountMinor.isBiggerThanValue(0))();

  /// Frais (et taxes) en unités mineures, dans la même devise.
  IntColumn get feesMinor =>
      integer()
      // ignore: recursive_getters
      .check(feesMinor.isBiggerOrEqualValue(0))();

  TextColumn get currency => text().withLength(min: 3, max: 3)();

  TextColumn get counterparty =>
      text().nullable().withLength(min: 1, max: 100)();

  TextColumn get reference => text().nullable().withLength(min: 1, max: 100)();

  /// Référence ou empreinte ; une même opération n'est stockée qu'une fois.
  TextColumn get dedupKey => text().unique()();

  /// Date et heure de l'opération (UTC).
  DateTimeColumn get occurredAt => dateTime()();

  /// Réception du SMS (UTC).
  DateTimeColumn get receivedAt => dateTime()();

  TextColumn get sender => text().withLength(min: 1, max: 100)();

  /// Texte brut du SMS, effacé dès la décision de l'utilisateur.
  TextColumn get rawBody => text().nullable().withLength(max: 2000)();

  IntColumn get parserVersion => integer()();

  TextColumn get status => textEnum<SmsImportStatus>()();

  /// Transaction créée à la validation ; sans clé étrangère SQL.
  TextColumn get transactionId =>
      text().nullable().withLength(min: 36, max: 36)();

  DateTimeColumn get createdAt => dateTime()();

  DateTimeColumn get decidedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
