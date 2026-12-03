import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Formats de date localisés selon la langue active de l'application.
///
/// Les données de format sont chargées par les délégués de localisation
/// Material, donc ces fonctions s'utilisent sous `MaterialApp`.
abstract final class AppDateFormat {
  /// « 28 nov. 2026 » (fr) / « Nov 28, 2026 » (en).
  static String day(BuildContext context, DateTime date) =>
      DateFormat.yMMMd(_locale(context)).format(date);

  /// « samedi 28 novembre » (fr) / « Saturday, November 28 » (en).
  static String dayLong(BuildContext context, DateTime date) =>
      DateFormat.MMMMEEEEd(_locale(context)).format(date);

  /// « novembre 2026 » (fr) / « November 2026 » (en).
  static String month(BuildContext context, DateTime date) =>
      DateFormat.yMMMM(_locale(context)).format(date);

  /// « 4 déc. 2026 09:15 » (fr) / « Dec 4, 2026 9:15 AM » (en).
  static String dateTime(BuildContext context, DateTime date) =>
      DateFormat.yMMMd(_locale(context)).add_jm().format(date);

  static String _locale(BuildContext context) =>
      Localizations.localeOf(context).toLanguageTag();
}
