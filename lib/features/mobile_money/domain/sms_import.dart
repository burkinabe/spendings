import '../../categories/domain/category.dart';
import 'parsed_mobile_money_sms.dart';

/// Dépôt ou retrait : mouvement entre espèces et portefeuille, ni dépense
/// ni revenu ; seuls ses frais sont enregistrés (D4 de la phase 4.5).
bool isCashMovement(MobileMoneyKind kind) =>
    kind == MobileMoneyKind.cashIn || kind == MobileMoneyKind.cashOut;

/// Sortant → dépense, entrant → revenu (D3 de la phase 4.5).
CategoryType categoryTypeOf(MobileMoneyDirection direction) =>
    switch (direction) {
      MobileMoneyDirection.outgoing => CategoryType.expense,
      MobileMoneyDirection.incoming => CategoryType.income,
    };

/// Aucune catégorie active du [type] demandé : la validation est
/// impossible (D5 de la phase 4.5).
final class NoActiveCategoryException implements Exception {
  const NoActiveCategoryException(this.type);

  final CategoryType type;

  @override
  String toString() => 'NoActiveCategoryException(${type.name})';
}

/// Où en est une opération détectée dans un SMS.
enum SmsImportStatus {
  /// En attente de validation (« À valider »).
  pending,

  /// Validée : une transaction a été créée.
  accepted,

  /// Ignorée par l'utilisateur.
  ignored,
}

/// Une opération Mobile Money détectée dans un SMS et gardée sur l'appareil.
///
/// Jamais synchronisée. Le texte brut [rawBody] n'existe que tant que la
/// proposition est [SmsImportStatus.pending].
final class SmsImport {
  const SmsImport({
    required this.id,
    required this.detected,
    required this.dedupKey,
    required this.sender,
    required this.receivedAt,
    required this.status,
    required this.createdAt,
    this.rawBody,
    this.transactionId,
    this.decidedAt,
  });

  final String id;

  /// Ce que le parseur a lu dans le SMS.
  final ParsedMobileMoneySms detected;

  /// Clé de dédoublonnage (voir [smsDedupKey]).
  final String dedupKey;

  final String sender;
  final DateTime receivedAt;
  final SmsImportStatus status;
  final DateTime createdAt;
  final String? rawBody;

  /// Transaction créée à la validation.
  final String? transactionId;

  final DateTime? decidedAt;
}

/// Clé qui identifie une même opération, quel que soit le nombre de fois où
/// son SMS est reçu ou relu.
///
/// Référence de l'opérateur si le SMS en porte une ; sinon empreinte
/// opérateur + montant + minute de l'opération + contrepartie (D3 de la
/// phase 4.4).
String smsDedupKey(ParsedMobileMoneySms sms) {
  final operator = sms.mobileOperator.name;
  final reference = sms.reference?.trim() ?? '';
  if (reference.isNotEmpty) return '$operator|ref|${reference.toUpperCase()}';

  final at = sms.occurredAt.toUtc();
  final minute = DateTime.utc(at.year, at.month, at.day, at.hour, at.minute);
  final counterparty = (sms.counterparty ?? '')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ')
      .toLowerCase();
  return '$operator|fp|${sms.amount.minorUnits}${sms.amount.currency.code}|'
      '${minute.toIso8601String()}|$counterparty';
}
