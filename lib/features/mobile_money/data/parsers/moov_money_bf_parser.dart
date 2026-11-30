import '../../../../core/money/money.dart';
import '../../domain/parsed_mobile_money_sms.dart';

/// Version du parseur Moov Money Burkina Faso.
///
/// À incrémenter dès que le résultat change pour un SMS déjà reconnu.
const moovMoneyBfParserVersion = 1;

/// Vrai si [sender] est l'expéditeur des SMS Moov Money Burkina.
///
/// Insensible à la casse et aux espaces (`Moov Money`, `MoovMoney`).
/// L'expéditeur `MOOV` seul (promos, réseau) n'est pas reconnu.
bool isMoovMoneySender(String sender) =>
    sender.replaceAll(RegExp(r'\s'), '').toLowerCase() == 'moovmoney';

/// Lit un SMS de confirmation Moov Money Burkina Faso.
///
/// Renvoie `null` pour tout SMS non reconnu, incomplet, ambigu ou décrivant
/// une opération échouée. Ne lève jamais d'exception.
ParsedMobileMoneySms? parseMoovMoneyBfSms(
  String body, {
  required DateTime receivedAt,
}) {
  try {
    return _parse(body, receivedAt);
  } on Object {
    return null;
  }
}

const _xof = Currency.xof;

/// Montant tel qu'écrit par Moov : `15 000,00`, `500,00`, `150`.
const _amount = r'(\d{1,3}(?: \d{3})+(?:,\d+)?|\d+(?:,\d+)?)';

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false);

final _failure = _re(r'[eé]chec|[eé]chou|annul');

/// « Vous avez recu 500,00 FCFA de credit du N via MOOV Money » : identique
/// que l'utilisateur ait payé ou qu'un tiers l'ait rechargé (D8).
final _airtimeReceived = _re(r'vous avez re[cç]u .*?\bde cr[eé]dit\b');

final _reference = _re(r'\b(?:TID|Ref)\s*:\s*([A-Z0-9]{10})\b');
final _date = _re(
  r'\bdate\s*:\s*(\d{2})/(\d{2})/(\d{4})\s+(\d{2}):(\d{2})(?::(\d{2}))?',
);
final _montant = _re(r'\bmontant\s*:\s*' + _amount + r'\s*FCFA');
final _cout = _re(r'\bcout\s*:\s*' + _amount + r'\s*FCFA');
final _fees = _re(r'\bfrais\s*:\s*' + _amount + r'\s*FCFA');

final _sent = _re(r'transfert national reussi pour\s+([^.]+)\.');
final _cashIn = _re(
  r'd[eé]p[oô]t d.argent reussi aupr[eè]s de\s*:\s*(.+?)\s+code agent',
);
final _merchant = _re(
  r'paiement reussi aupr[eè]s du marchand\s+(.+?)\s+code marchand',
);
final _bill = _re(r'^(\w+) recharge reussie');
final _dataBundle = _re(r'vous venez de souscrire .*?\bpour le\s+(\d+)');
final _airtimeOther = _re(
  r'vous avez recharg[eé] le\s+(\d+)\s+via moov money avec\s+' +
      _amount +
      r'\s*FCFA',
);
final _received = _re(
  r'vous avez re[cç]u\s+' + _amount + r'\s*FCFA de\s+([^.]+)\.',
);

ParsedMobileMoneySms? _parse(String body, DateTime receivedAt) {
  final text = body.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.isEmpty ||
      _failure.hasMatch(text) ||
      _airtimeReceived.hasMatch(text)) {
    return null;
  }

  final reference = _reference.firstMatch(text)?.group(1)?.toUpperCase();
  if (reference == null) return null;

  final fees = _optionalAmount(_fees, text);
  if (fees == null) return null;

  MobileMoneyKind kind;
  String? amountText;
  String? counterparty;

  RegExpMatch? m;
  if ((m = _sent.firstMatch(text)) != null) {
    kind = MobileMoneyKind.transferSent;
    amountText = _montant.firstMatch(text)?.group(1);
    counterparty = m!.group(1);
  } else if ((m = _cashIn.firstMatch(text)) != null) {
    kind = MobileMoneyKind.cashIn;
    amountText = _montant.firstMatch(text)?.group(1);
    counterparty = m!.group(1);
  } else if ((m = _merchant.firstMatch(text)) != null) {
    kind = MobileMoneyKind.merchantPayment;
    amountText = _montant.firstMatch(text)?.group(1);
    counterparty = m!.group(1);
  } else if ((m = _bill.firstMatch(text)) != null) {
    kind = MobileMoneyKind.merchantPayment;
    amountText = _montant.firstMatch(text)?.group(1);
    counterparty = m!.group(1)!.toUpperCase();
  } else if ((m = _dataBundle.firstMatch(text)) != null) {
    kind = MobileMoneyKind.airtime;
    amountText = _cout.firstMatch(text)?.group(1);
    counterparty = m!.group(1);
  } else if ((m = _airtimeOther.firstMatch(text)) != null) {
    kind = MobileMoneyKind.airtime;
    amountText = m!.group(2);
    counterparty = m.group(1);
  } else if ((m = _received.firstMatch(text)) != null) {
    kind = MobileMoneyKind.transferReceived;
    amountText = m!.group(1);
    counterparty = m.group(2);
  } else {
    return null;
  }

  final amount = amountText == null ? null : _parseXof(amountText);
  if (amount == null || amount <= 0) return null;

  final name = counterparty?.trim();

  return ParsedMobileMoneySms(
    mobileOperator: MobileMoneyOperator.moovMoney,
    country: 'BF',
    kind: kind,
    direction: switch (kind) {
      MobileMoneyKind.transferReceived ||
      MobileMoneyKind.cashIn => MobileMoneyDirection.incoming,
      _ => MobileMoneyDirection.outgoing,
    },
    amount: Money(amount, _xof),
    fees: Money(fees, _xof),
    counterparty: (name == null || name.isEmpty) ? null : name,
    reference: reference,
    occurredAt: _dateOf(text) ?? receivedAt.toUtc(),
    parserVersion: moovMoneyBfParserVersion,
  );
}

/// Montant facultatif (`Frais: 0,00 FCFA`) : 0 s'il est absent, `null` s'il
/// est illisible.
int? _optionalAmount(RegExp pattern, String text) {
  final value = pattern.firstMatch(text)?.group(1);
  if (value == null) return 0;
  return _parseXof(value);
}

/// Lit un montant XOF entier, sans jamais passer par un `double`.
///
/// Espace = séparateur de milliers (groupes de 3), virgule = décimales, qui
/// doivent être nulles. Renvoie `null` si le texte est illisible.
int? _parseXof(String raw) {
  final match = RegExp(r'^(\d{1,3}(?: \d{3})+|\d+)(?:,(\d+))?$')
      .firstMatch(raw);
  if (match == null) return null;
  final fraction = match.group(2);
  if (fraction != null && fraction.replaceAll('0', '').isNotEmpty) {
    return null;
  }
  final digits = match.group(1)!.replaceAll(' ', '');
  if (digits.length > 15) return null;
  return int.parse(digits);
}

/// Ligne `Date: JJ/MM/AAAA HH:MM[:SS]` (heure du Burkina = UTC), ou `null`
/// si elle est absente ou n'existe pas dans le calendrier.
DateTime? _dateOf(String text) {
  final m = _date.firstMatch(text);
  if (m == null) return null;
  final day = int.parse(m.group(1)!);
  final month = int.parse(m.group(2)!);
  final year = int.parse(m.group(3)!);
  final hour = int.parse(m.group(4)!);
  final minute = int.parse(m.group(5)!);
  final second = int.parse(m.group(6) ?? '0');
  final date = DateTime.utc(year, month, day, hour, minute, second);
  final valid =
      date.year == year &&
      date.month == month &&
      date.day == day &&
      date.hour == hour &&
      date.minute == minute &&
      date.second == second;
  return valid ? date : null;
}
