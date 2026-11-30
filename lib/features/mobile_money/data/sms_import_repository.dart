import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../../../data/database/app_database.dart';
import '../../../data/database/database_providers.dart';
import '../../transactions/domain/transaction.dart';
import '../domain/parsed_mobile_money_sms.dart';
import '../domain/sms_import.dart';
import 'parsers/mobile_money_sms_parser.dart';

/// Issue de [SmsImportRepository.importSms].
enum SmsImportResult {
  /// Nouvelle proposition en attente de validation.
  imported,

  /// Opération déjà connue (proposition existante, quel que soit son
  /// statut, ou transaction SMS de même référence) : rien n'est ajouté.
  duplicate,

  /// Expéditeur inconnu, SMS non reconnu ou trop long : rien n'est stocké.
  unrecognised,
}

/// Opérations Mobile Money détectées dans les SMS, gardées sur l'appareil
/// en attendant la décision de l'utilisateur (phase 4.4).
class SmsImportRepository {
  SmsImportRepository(this._db, this._now);

  final AppDatabase _db;
  final DateTime Function() _now;

  /// Au-delà, le SMS n'est ni analysé ni stocké.
  static const maxBodyLength = 2000;

  static const _maxReferenceLength = 100;
  static const _maxCounterpartyLength = 100;
  static const _maxSenderLength = 100;

  /// Analyse un SMS reçu de [sender] et, s'il décrit une opération nouvelle,
  /// l'enregistre en attente de validation.
  ///
  /// N'enregistre jamais de transaction ; ne stocke jamais un SMS non
  /// reconnu. Idempotent : le même SMS donne `imported` puis `duplicate`.
  Future<SmsImportResult> importSms({
    required String sender,
    required String body,
    required DateTime receivedAt,
  }) async {
    final trimmedSender = sender.trim();
    if (body.length > maxBodyLength ||
        trimmedSender.isEmpty ||
        trimmedSender.length > _maxSenderLength) {
      return SmsImportResult.unrecognised;
    }
    final detected = parseMobileMoneySms(
      sender: trimmedSender,
      body: body,
      receivedAt: receivedAt,
    );
    if (detected == null) return SmsImportResult.unrecognised;

    final reference = detected.reference?.trim();
    if (reference != null && reference.length > _maxReferenceLength) {
      return SmsImportResult.unrecognised;
    }
    final dedupKey = smsDedupKey(detected);

    return _db.transaction(() async {
      final known =
          await (_db.selectOnly(_db.smsImports)
                ..addColumns([_db.smsImports.id])
                ..where(_db.smsImports.dedupKey.equals(dedupKey))
                ..limit(1))
              .getSingleOrNull();
      if (known != null) return SmsImportResult.duplicate;

      if (reference != null && reference.isNotEmpty) {
        // Même supprimée, une transaction SMS de même référence n'est pas
        // reproposée (restauration depuis Drive, suppression volontaire).
        final transaction =
            await (_db.selectOnly(_db.transactions)
                  ..addColumns([_db.transactions.id])
                  ..where(
                    _db.transactions.source.equalsValue(TransactionSource.sms) &
                        _db.transactions.externalRef.equals(reference),
                  )
                  ..limit(1))
                .getSingleOrNull();
        if (transaction != null) return SmsImportResult.duplicate;
      }

      await _db
          .into(_db.smsImports)
          .insert(
            SmsImportsCompanion.insert(
              id: const Uuid().v4(),
              mobileOperator: detected.mobileOperator,
              country: detected.country,
              kind: detected.kind,
              direction: detected.direction,
              amountMinor: detected.amount.minorUnits,
              feesMinor: detected.fees.minorUnits,
              currency: detected.amount.currency.code,
              counterparty: Value(_counterparty(detected.counterparty)),
              reference: Value(
                reference == null || reference.isEmpty ? null : reference,
              ),
              dedupKey: dedupKey,
              occurredAt: detected.occurredAt.toUtc(),
              receivedAt: receivedAt.toUtc(),
              sender: trimmedSender,
              rawBody: Value(body),
              parserVersion: detected.parserVersion,
              status: SmsImportStatus.pending,
              createdAt: _now().toUtc(),
            ),
          );
      return SmsImportResult.imported;
    });
  }

  /// Propositions en attente, de la plus récente à la plus ancienne.
  Stream<List<SmsImport>> watchPending() =>
      (_db.select(_db.smsImports)
            ..where((t) => t.status.equalsValue(SmsImportStatus.pending))
            ..orderBy([
              (t) => OrderingTerm.desc(t.occurredAt),
              (t) => OrderingTerm.desc(t.id),
            ]))
          .watch()
          .map((rows) => rows.map(toDomain).toList());

  /// Nombre de propositions en attente.
  Stream<int> watchPendingCount() {
    final count = _db.smsImports.id.count();
    return (_db.selectOnly(_db.smsImports)
          ..addColumns([count])
          ..where(_db.smsImports.status.equalsValue(SmsImportStatus.pending)))
        .watchSingle()
        .map((row) => row.read(count) ?? 0);
  }

  /// Marque la proposition [id] validée par la création de la transaction
  /// [transactionId] ; efface le texte brut.
  ///
  /// Lève [StateError] si [id] n'est pas une proposition en attente.
  Future<void> markAccepted(String id, {required String transactionId}) {
    if (transactionId.length != 36) {
      throw ArgumentError.value(
        transactionId,
        'transactionId',
        'Identifiant de transaction invalide',
      );
    }
    return _decide(
      id,
      SmsImportStatus.accepted,
      transactionId: Value(transactionId),
    );
  }

  /// Marque la proposition [id] ignorée ; efface le texte brut.
  ///
  /// Lève [StateError] si [id] n'est pas une proposition en attente.
  Future<void> markIgnored(String id) => _decide(id, SmsImportStatus.ignored);

  Future<void> _decide(
    String id,
    SmsImportStatus status, {
    Value<String?> transactionId = const Value.absent(),
  }) async {
    final updated =
        await (_db.update(_db.smsImports)..where(
              (t) =>
                  t.id.equals(id) &
                  t.status.equalsValue(SmsImportStatus.pending),
            ))
            .write(
              SmsImportsCompanion(
                status: Value(status),
                transactionId: transactionId,
                decidedAt: Value(_now().toUtc()),
                rawBody: const Value(null),
              ),
            );
    if (updated == 0) {
      throw StateError('Aucune proposition en attente d\'identifiant $id');
    }
  }

  static String? _counterparty(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    return trimmed.length <= _maxCounterpartyLength
        ? trimmed
        : trimmed.substring(0, _maxCounterpartyLength);
  }

  /// Convertit une ligne de la base en modèle du domaine.
  static SmsImport toDomain(SmsImportRow row) {
    final currency = Currency.fromCode(row.currency);
    return SmsImport(
      id: row.id,
      detected: ParsedMobileMoneySms(
        mobileOperator: row.mobileOperator,
        country: row.country,
        kind: row.kind,
        direction: row.direction,
        amount: Money(row.amountMinor, currency),
        fees: Money(row.feesMinor, currency),
        counterparty: row.counterparty,
        reference: row.reference,
        occurredAt: row.occurredAt.toUtc(),
        parserVersion: row.parserVersion,
      ),
      dedupKey: row.dedupKey,
      sender: row.sender,
      receivedAt: row.receivedAt.toUtc(),
      status: row.status,
      createdAt: row.createdAt.toUtc(),
      rawBody: row.rawBody,
      transactionId: row.transactionId,
      decidedAt: row.decidedAt?.toUtc(),
    );
  }
}

final smsImportRepositoryProvider = Provider<SmsImportRepository>(
  (ref) => SmsImportRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(clockProvider),
  ),
);
