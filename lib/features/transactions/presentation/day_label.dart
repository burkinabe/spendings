import 'package:intl/intl.dart';

import '../../../core/local_date.dart';
import '../../../l10n/app_localizations.dart';

/// Libellé d'en-tête d'un jour : « Aujourd'hui », « Hier », sinon le jour de
/// la semaine et la date, avec l'année si elle diffère de celle de [today].
///
/// [locale] est un tag de langue (`fr`, `en`…).
String dayLabel(
  LocalDate date, {
  required LocalDate today,
  required AppLocalizations l10n,
  required String locale,
}) {
  if (date == today) return l10n.transactionsToday;
  final yesterday = LocalDate.fromDateTime(
    DateTime(today.year, today.month, today.day - 1),
  );
  if (date == yesterday) return l10n.transactionsYesterday;
  final format = date.year == today.year
      ? DateFormat.MMMMEEEEd(locale)
      : DateFormat.yMMMMEEEEd(locale);
  return format.format(date.toDateTime());
}
