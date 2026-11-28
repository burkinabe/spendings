/// Un jour civil (année, mois, jour), sans heure ni fuseau horaire.
///
/// Stocké en texte `YYYY-MM-DD` : une dépense saisie un jour donné reste sur
/// ce jour, quel que soit le fuseau de l'appareil qui la lit.
final class LocalDate implements Comparable<LocalDate> {
  LocalDate(this.year, this.month, this.day) {
    final normalized = DateTime.utc(year, month, day);
    if (normalized.year != year ||
        normalized.month != month ||
        normalized.day != day) {
      throw ArgumentError('Date invalide : $year-$month-$day');
    }
  }

  /// Le jour civil de [dateTime] dans son propre fuseau (local ou UTC).
  factory LocalDate.fromDateTime(DateTime dateTime) =>
      LocalDate(dateTime.year, dateTime.month, dateTime.day);

  /// Lit `YYYY-MM-DD` ; lève [FormatException] si le texte est invalide.
  factory LocalDate.parse(String text) {
    final match = _pattern.firstMatch(text);
    if (match == null) throw FormatException('Date invalide', text);
    try {
      return LocalDate(
        int.parse(match[1]!),
        int.parse(match[2]!),
        int.parse(match[3]!),
      );
    } on ArgumentError {
      throw FormatException('Date invalide', text);
    }
  }

  static final _pattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  final int year;
  final int month;
  final int day;

  /// Minuit local de ce jour, pour l'affichage et les sélecteurs de date.
  DateTime toDateTime() => DateTime(year, month, day);

  /// `YYYY-MM-DD`.
  String toIso() =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  @override
  int compareTo(LocalDate other) => toIso().compareTo(other.toIso());

  bool isBefore(LocalDate other) => compareTo(other) < 0;
  bool isAfter(LocalDate other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) =>
      other is LocalDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => toIso();
}
