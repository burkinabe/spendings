import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/clock.dart';
import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../../data/database/app_database.dart';
import '../../../data/database/database_providers.dart';
import '../../categories/data/category_repository.dart';
import '../../categories/data/default_categories.dart';
import '../../categories/domain/category.dart';
import '../../transactions/data/transaction_repository.dart';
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
  /// [transactionId] est absent pour un dépôt ou un retrait sans frais : rien
  /// n'est alors enregistré (D4 de la phase 4.5).
  ///
  /// Lève [StateError] si [id] n'est pas une proposition en attente.
  Future<void> markAccepted(String id, {String? transactionId}) {
    if (transactionId != null && transactionId.length != 36) {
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

  /// Catégorie proposée pour valider [sms] (D6 de la phase 4.5), ou `null`
  /// pour un dépôt ou un retrait (seuls les frais sont enregistrés) ou s'il
  /// n'existe aucune catégorie active du bon type.
  ///
  /// 1. celle de la dernière proposition validée pour la même contrepartie
  ///    (même opérateur, même sens), si sa transaction existe encore et que
  ///    sa catégorie est active ;
  /// 2. sinon celle de la nature de l'opération ;
  /// 3. sinon « Autres dépenses » / « Autres revenus », sinon la première
  ///    catégorie active du type.
  Future<Category?> suggestCategory(SmsImport sms) async {
    final detected = sms.detected;
    if (isCashMovement(detected.kind)) return null;
    final type = categoryTypeOf(detected.direction);
    final active = await _categories.activeByType(type);
    Category? byId(String id) => active.where((c) => c.id == id).firstOrNull;

    final learned = await _learnedCategoryId(detected);
    final learnedCategory = learned == null ? null : byId(learned);
    if (learnedCategory != null) return learnedCategory;

    final key = switch (detected.kind) {
      MobileMoneyKind.airtime => 'phone_internet',
      MobileMoneyKind.merchantPayment
          when _utilityPayees.contains(detected.counterparty?.toUpperCase()) =>
        'utilities',
      MobileMoneyKind.merchantPayment => 'shopping',
      MobileMoneyKind.transferReceived => _otherIncomeKey,
      _ => type == CategoryType.income ? _otherIncomeKey : otherExpenseKey,
    };
    final fallbackKey = type == CategoryType.income
        ? _otherIncomeKey
        : otherExpenseKey;
    return byId(defaultCategoryId(key)) ??
        byId(defaultCategoryId(fallbackKey)) ??
        active.firstOrNull;
  }

  /// Catégorie de la dernière proposition validée pour la même
  /// contrepartie, si sa transaction existe encore.
  Future<String?> _learnedCategoryId(ParsedMobileMoneySms detected) async {
    final counterparty = _normalize(detected.counterparty);
    if (counterparty.isEmpty) return null;
    final rows =
        await (_db.select(_db.smsImports)
              ..where(
                (t) =>
                    t.status.equalsValue(SmsImportStatus.accepted) &
                    t.mobileOperator.equalsValue(detected.mobileOperator) &
                    t.direction.equalsValue(detected.direction) &
                    t.transactionId.isNotNull() &
                    t.counterparty.isNotNull(),
              )
              ..orderBy([
                (t) => OrderingTerm.desc(t.decidedAt),
                (t) => OrderingTerm.desc(t.id),
              ]))
            .get();
    for (final row in rows) {
      if (isCashMovement(row.kind)) continue;
      if (_normalize(row.counterparty) != counterparty) continue;
      final transaction = await _transactions.findById(row.transactionId!);
      if (transaction != null) return transaction.categoryId;
    }
    return null;
  }

  /// Valide la proposition [id] (D3 à D7 de la phase 4.5) et renvoie les
  /// identifiants des transactions créées (à passer à [undoDecision]).
  ///
  /// Crée, dans une seule transaction SQL : la transaction de l'opération
  /// (sauf dépôt ou retrait) dans [categoryId] ou, à défaut, la catégorie
  /// suggérée ; une dépense séparée pour les frais s'il y en a ; puis marque
  /// la proposition acceptée.
  ///
  /// Lève [StateError] si [id] n'est pas en attente, [ArgumentError] si
  /// [categoryId] n'est pas une catégorie active du bon type, et
  /// [NoActiveCategoryException] s'il n'existe aucune catégorie utilisable.
  Future<List<String>> accept(String id, {String? categoryId}) =>
      _db.transaction(() async {
        final row =
            await (_db.select(_db.smsImports)..where(
                  (t) =>
                      t.id.equals(id) &
                      t.status.equalsValue(SmsImportStatus.pending),
                ))
                .getSingleOrNull();
        if (row == null) {
          throw StateError('Aucune proposition en attente d\'identifiant $id');
        }
        final sms = toDomain(row);
        final detected = sms.detected;
        final date = LocalDate.fromDateTime(detected.occurredAt.toLocal());
        final note = _note(detected.counterparty);
        final created = <String>[];

        if (!isCashMovement(detected.kind)) {
          final type = categoryTypeOf(detected.direction);
          final Category category;
          if (categoryId != null) {
            final chosen = await _categories.findById(categoryId);
            if (chosen == null || chosen.isArchived || chosen.type != type) {
              throw ArgumentError.value(
                categoryId,
                'categoryId',
                'Catégorie active du bon type attendue',
              );
            }
            category = chosen;
          } else {
            category =
                await suggestCategory(sms) ??
                (throw NoActiveCategoryException(type));
          }
          final transaction = await _transactions.addTransaction(
            type: type == CategoryType.income
                ? TransactionType.income
                : TransactionType.expense,
            amount: detected.amount,
            date: date,
            categoryId: category.id,
            note: note,
            source: TransactionSource.sms,
            externalRef: detected.reference,
          );
          created.add(transaction.id);
        }

        if (detected.fees.isPositive) {
          final feesCategory =
              await _categories.mobileMoneyFeesCategory() ??
              (throw const NoActiveCategoryException(CategoryType.expense));
          final fees = await _transactions.addTransaction(
            type: TransactionType.expense,
            amount: detected.fees,
            date: date,
            categoryId: feesCategory.id,
            note: note,
            source: TransactionSource.sms,
            externalRef: detected.reference,
          );
          created.add(fees.id);
        }

        await markAccepted(id, transactionId: created.firstOrNull);
        return created;
      });

  /// Annule la décision prise sur [id] : la proposition revient en attente
  /// et les transactions [transactionIds] créées à la validation sont
  /// supprimées logiquement (D8 de la phase 4.5). Le texte brut, déjà
  /// effacé, n'est pas restauré.
  ///
  /// Lève [StateError] si [id] n'est pas une proposition décidée.
  Future<void> undoDecision(
    String id, {
    List<String> transactionIds = const [],
  }) => _db.transaction(() async {
    final updated =
        await (_db.update(_db.smsImports)..where(
              (t) =>
                  t.id.equals(id) &
                  t.status.equalsValue(SmsImportStatus.pending).not(),
            ))
            .write(
              const SmsImportsCompanion(
                status: Value(SmsImportStatus.pending),
                transactionId: Value(null),
                decidedAt: Value(null),
              ),
            );
    if (updated == 0) {
      throw StateError('Aucune proposition décidée d\'identifiant $id');
    }
    for (final transactionId in transactionIds) {
      await _transactions.delete(transactionId);
    }
  });

  CategoryRepository get _categories => CategoryRepository(_db, _now);

  TransactionRepository get _transactions => TransactionRepository(_db, _now);

  static const _otherIncomeKey = 'other_income';

  /// Bénéficiaires d'un paiement classés en « Factures ».
  static const _utilityPayees = {'SONABEL', 'ONEA'};

  static String _normalize(String? value) =>
      (value ?? '').trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  /// Note = contrepartie (au plus 100 caractères dans `sms_imports`, donc
  /// toujours sous la limite de 200 des notes).
  static String? _note(String? counterparty) => normalizeNote(counterparty);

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
