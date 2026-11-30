import '../../../../core/money/money.dart';
import '../../domain/parsed_mobile_money_sms.dart';

/// Version du parseur Orange Money Burkina Faso.
///
/// À incrémenter dès que le résultat change pour un SMS déjà reconnu.
const orangeMoneyBfParserVersion = 1;

/// Vrai si [sender] est l'expéditeur des SMS Orange Money Burkina.
///
/// Insensible à la casse et aux espaces (`OrangeMoney`, `Orange Money`).
/// L'expéditeur `Orange` seul (promos, crédit) n'est pas reconnu.
bool isOrangeMoneySender(String sender) =>
    sender.replaceAll(RegExp(r'\s'), '').toLowerCase() == 'orangemoney';

/// Lit un SMS de confirmation Orange Money Burkina Faso.
///
/// Renvoie `null` pour tout SMS non reconnu, incomplet ou décrivant une
/// opération échouée. Ne lève jamais d'exception.
ParsedMobileMoneySms? parseOrangeMoneyBfSms(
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

/// Montant tel qu'écrit par Orange : `5,000.00`, `25000.0`, `1050`.
const _amount = r'(\d[\d,]*(?:\.\d+)?)';

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false);

final _failure = _re(r'echou|annulation');

/// Référence : préfixe (2 lettres), `AAMMJJ.HHMM`, puis un identifiant.
final _reference = _re(r'\b([A-Z]{2})(\d{6})\.(\d{4})\.([A-Z0-9]+)\b');

final _fees = _re(r'frais\s*:\s*' + _amount + r'?\s*FCFA');
final _tax = _re(r'taxe\s*:\s*' + _amount + r'?\s*FCFA');

final _sent = _re(
  r'vous avez transfere\s+' +
      _amount +
      r'\s*FCFA.*?\bau numero\s+(\d+)\s*,?\s*([^.]*)\.',
);
final _received = _re(
  r'vous avez recu\s+' +
      _amount +
      r'\s*FCFA.*?\b(?:du|de)\s+(\d+)\s*[,\s]\s*([^.]*)\.',
);
final _cashOut = _re(
  r'vous avez retire\s+' +
      _amount +
      r'\s*FCFA\s+aupres de l\W?agent\s+(\d+)\s*([^,.]*)',
);
final _payment = _re(
  r'votre paiement de\s+' +
      _amount +
      r'\s*FCFA a\s+(.+?)\s+a ete effectue avec succes',
);
final _airtimeOther = _re(
  r'vous avez envoye\s+' +
      _amount +
      r'\s*FCFA d\W?unites orange au numero\s+(\d+)',
);

/// Bénéficiaires d'un paiement qui sont un achat de crédit ou de forfait.
const _airtimePayees = {'unite airtime', 'forfait internet'};

ParsedMobileMoneySms? _parse(String body, DateTime receivedAt) {
  final text = body.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.isEmpty || _failure.hasMatch(text)) return null;

  final ref = _reference.firstMatch(text);
  if (ref == null) return null;
  final prefix = ref.group(1)!.toUpperCase();
  final reference = ref.group(0)!.toUpperCase();
  final occurredAt =
      _dateFromReference(ref.group(2)!, ref.group(3)!) ?? receivedAt.toUtc();

  final fees = _optionalAmount(_fees, text);
  final tax = _optionalAmount(_tax, text);
  if (fees == null || tax == null) return null;

  MobileMoneyKind kind;
  String amountText;
  String? counterparty;

  RegExpMatch? m;
  switch (prefix) {
    case 'PP':
      if ((m = _sent.firstMatch(text)) != null) {
        kind = MobileMoneyKind.transferSent;
      } else if ((m = _received.firstMatch(text)) != null) {
        kind = MobileMoneyKind.transferReceived;
      } else {
        return null;
      }
      amountText = m!.group(1)!;
      counterparty = _nameOrNumber(m.group(3), m.group(2)!);
    case 'CI':
      m = _received.firstMatch(text);
      if (m == null) return null;
      kind = MobileMoneyKind.cashIn;
      amountText = m.group(1)!;
      counterparty = _nameOrNumber(m.group(3), m.group(2)!);
    case 'CO':
      m = _cashOut.firstMatch(text);
      if (m == null) return null;
      kind = MobileMoneyKind.cashOut;
      amountText = m.group(1)!;
      counterparty = _nameOrNumber(m.group(3), m.group(2)!);
    case 'MP':
      m = _payment.firstMatch(text);
      if (m == null) return null;
      amountText = m.group(1)!;
      final payee = _collapseRepeated(m.group(2)!);
      if (_airtimePayees.contains(payee.toLowerCase())) {
        kind = MobileMoneyKind.airtime;
        counterparty = null;
      } else {
        kind = MobileMoneyKind.merchantPayment;
        counterparty = payee;
      }
    case 'MO':
      m = _airtimeOther.firstMatch(text);
      if (m == null) return null;
      kind = MobileMoneyKind.airtime;
      amountText = m.group(1)!;
      counterparty = m.group(2);
    default:
      return null;
  }

  final amount = _parseXof(amountText);
  if (amount == null || amount <= 0) return null;

  return ParsedMobileMoneySms(
    mobileOperator: MobileMoneyOperator.orangeMoney,
    country: 'BF',
    kind: kind,
    direction: switch (kind) {
      MobileMoneyKind.transferReceived ||
      MobileMoneyKind.cashIn => MobileMoneyDirection.incoming,
      _ => MobileMoneyDirection.outgoing,
    },
    amount: Money(amount, _xof),
    fees: Money(fees + tax, _xof),
    counterparty: counterparty,
    reference: reference,
    occurredAt: occurredAt,
    parserVersion: orangeMoneyBfParserVersion,
  );
}

/// Montant facultatif (`Frais: 0.0 FCFA`, `Frais:  FCFA`) : 0 s'il est vide
/// ou absent, `null` s'il est illisible.
int? _optionalAmount(RegExp pattern, String text) {
  final match = pattern.firstMatch(text);
  final value = match?.group(1);
  if (value == null) return 0;
  return _parseXof(value);
}

/// Lit un montant XOF entier, sans jamais passer par un `double`.
///
/// Virgule = séparateur de milliers (groupes de 3), point = décimales, qui
/// doivent être nulles. Renvoie `null` si le texte est illisible.
int? _parseXof(String raw) {
  final match = RegExp(r'^(\d{1,3}(?:,\d{3})+|\d+)(?:\.(\d+))?$')
      .firstMatch(raw);
  if (match == null) return null;
  final fraction = match.group(2);
  if (fraction != null && fraction.replaceAll('0', '').isNotEmpty) {
    return null;
  }
  final digits = match.group(1)!.replaceAll(',', '');
  if (digits.length > 15) return null;
  return int.parse(digits);
}

/// Date de la référence (`AAMMJJ`, `HHMM`, heure du Burkina = UTC), ou
/// `null` si elle n'existe pas dans le calendrier.
DateTime? _dateFromReference(String yymmdd, String hhmm) {
  final year = 2000 + int.parse(yymmdd.substring(0, 2));
  final month = int.parse(yymmdd.substring(2, 4));
  final day = int.parse(yymmdd.substring(4, 6));
  final hour = int.parse(hhmm.substring(0, 2));
  final minute = int.parse(hhmm.substring(2, 4));
  final date = DateTime.utc(year, month, day, hour, minute);
  final valid =
      date.year == year &&
      date.month == month &&
      date.day == day &&
      date.hour == hour &&
      date.minute == minute;
  return valid ? date : null;
}

/// Le nom s'il est présent, sinon le numéro.
String _nameOrNumber(String? name, String number) {
  final trimmed = name?.trim() ?? '';
  return trimmed.isEmpty ? number : trimmed;
}

/// `ACCEPTEUR X ACCEPTEUR X` → `ACCEPTEUR X` (Orange répète parfois le nom).
String _collapseRepeated(String name) {
  final words = name.trim().split(' ');
  if (words.length.isEven) {
    final half = words.length ~/ 2;
    final first = words.sublist(0, half).join(' ');
    if (first == words.sublist(half).join(' ')) return first;
  }
  return words.join(' ');
}
