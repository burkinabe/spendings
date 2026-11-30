import '../../domain/parsed_mobile_money_sms.dart';
import 'moov_money_bf_parser.dart';
import 'orange_money_bf_parser.dart';

/// Vrai si [sender] est un expéditeur Mobile Money reconnu.
///
/// Seuls les SMS de ces expéditeurs sont analysés (mission).
bool isMobileMoneySender(String sender) =>
    isOrangeMoneySender(sender) || isMoovMoneySender(sender);

/// Point d'entrée unique : lit un SMS Mobile Money avec le parseur de son
/// expéditeur.
///
/// Le parseur est choisi **uniquement** d'après [sender] : un expéditeur
/// inconnu donne `null` sans que [body] soit lu. Ne lève jamais d'exception.
ParsedMobileMoneySms? parseMobileMoneySms({
  required String sender,
  required String body,
  required DateTime receivedAt,
}) {
  if (isOrangeMoneySender(sender)) {
    return parseOrangeMoneyBfSms(body, receivedAt: receivedAt);
  }
  if (isMoovMoneySender(sender)) {
    return parseMoovMoneyBfSms(body, receivedAt: receivedAt);
  }
  return null;
}
