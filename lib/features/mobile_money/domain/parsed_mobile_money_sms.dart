import '../../../core/money/money.dart';

/// Opérateur Mobile Money à l'origine d'un SMS.
enum MobileMoneyOperator { orangeMoney, moovMoney }

/// Nature de l'opération décrite par le SMS.
enum MobileMoneyKind {
  /// Envoi d'argent à un particulier.
  transferSent,

  /// Réception d'argent d'un particulier.
  transferReceived,

  /// Retrait d'espèces chez un agent.
  cashOut,

  /// Dépôt d'espèces chez un agent.
  cashIn,

  /// Paiement d'un marchand ou d'une facture.
  merchantPayment,

  /// Achat de crédit ou de forfait, pour soi ou pour un tiers.
  airtime,
}

/// Sens du mouvement, vu depuis le portefeuille Mobile Money.
enum MobileMoneyDirection { incoming, outgoing }

/// Une opération Mobile Money reconnue dans un SMS.
///
/// Purement factuelle : le parseur ne décide pas s'il s'agit d'une dépense ou
/// d'un revenu (étape 4.5). Ne contient jamais le texte brut du SMS.
final class ParsedMobileMoneySms {
  ParsedMobileMoneySms({
    required this.mobileOperator,
    required this.country,
    required this.kind,
    required this.direction,
    required this.amount,
    required this.fees,
    required this.counterparty,
    required this.reference,
    required this.occurredAt,
    required this.parserVersion,
  }) : assert(amount.isPositive, 'Le montant doit être strictement positif'),
       assert(!fees.isNegative, 'Les frais ne peuvent pas être négatifs'),
       assert(
         fees.currency == amount.currency,
         'Frais et montant doivent être dans la même devise',
       );

  final MobileMoneyOperator mobileOperator;

  /// Code pays ISO 3166-1 alpha-2, ex. `BF`.
  final String country;

  final MobileMoneyKind kind;
  final MobileMoneyDirection direction;

  /// Montant de l'opération, hors frais ; toujours positif.
  final Money amount;

  /// Frais et taxes prélevés par l'opérateur ; zéro s'il n'y en a pas.
  final Money fees;

  /// Nom (ou à défaut numéro) de l'autre partie ; `null` s'il n'y en a pas.
  final String? counterparty;

  /// Référence de transaction de l'opérateur.
  final String? reference;

  /// Date et heure de l'opération, en UTC.
  final DateTime occurredAt;

  /// Version du parseur qui a produit ce résultat.
  final int parserVersion;

  @override
  bool operator ==(Object other) =>
      other is ParsedMobileMoneySms &&
      other.mobileOperator == mobileOperator &&
      other.country == country &&
      other.kind == kind &&
      other.direction == direction &&
      other.amount == amount &&
      other.fees == fees &&
      other.counterparty == counterparty &&
      other.reference == reference &&
      other.occurredAt == occurredAt &&
      other.parserVersion == parserVersion;

  @override
  int get hashCode => Object.hash(
    mobileOperator,
    country,
    kind,
    direction,
    amount,
    fees,
    counterparty,
    reference,
    occurredAt,
    parserVersion,
  );

  @override
  String toString() =>
      'ParsedMobileMoneySms(${mobileOperator.name} $country, ${kind.name}, '
      '${direction.name}, amount: ${amount.minorUnits} ${amount.currency}, '
      'fees: ${fees.minorUnits}, counterparty: $counterparty, '
      'reference: $reference, occurredAt: ${occurredAt.toIso8601String()}, '
      'v$parserVersion)';
}
