import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../debts/domain/debt.dart';
import '../../debts/domain/debt_totals.dart';
import '../../people/domain/person.dart';

/// Heure locale des rappels (D1 de l'étape 7.2).
const reminderHour = 9;

/// Nombre de jours entre le rappel « bientôt » et l'échéance (D1).
const reminderLeadDays = 3;

/// Nombre maximal de rappels en attente (D2 : limite de 64 sur iOS).
const maxPendingReminders = 60;

/// Moment d'un rappel par rapport à l'échéance.
enum ReminderKind {
  /// Trois jours avant l'échéance.
  soon,

  /// Le jour de l'échéance.
  today,
}

/// Un rappel à programmer. Ne contient jamais de montant (D5).
final class DueReminder {
  const DueReminder({
    required this.notificationId,
    required this.debtId,
    required this.kind,
    required this.direction,
    required this.at,
    this.personName,
  });

  /// Identifiant entier stable de la notification (D2).
  final int notificationId;

  final String debtId;
  final ReminderKind kind;
  final DebtDirection direction;

  /// Nom de la personne, `null` si elle est absente ou supprimée.
  final String? personName;

  /// Heure locale de l'envoi.
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is DueReminder &&
      other.notificationId == notificationId &&
      other.debtId == debtId &&
      other.kind == kind &&
      other.direction == direction &&
      other.personName == personName &&
      other.at == at;

  @override
  int get hashCode =>
      Object.hash(notificationId, debtId, kind, direction, personName, at);

  @override
  String toString() => 'DueReminder($debtId, ${kind.name}, $at)';
}

/// Identifiant de notification de ([debtId], [kind]) : 31 bits au plus, le
/// dernier bit distingue les deux rappels d'une même dette (D2).
int notificationIdFor(String debtId, ReminderKind kind) {
  // FNV-1a 32 bits, stable d'un lancement à l'autre.
  var hash = 0x811c9dc5;
  for (final unit in debtId.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return ((hash & 0x3fffffff) << 1) | (kind == ReminderKind.today ? 1 : 0);
}

/// Les rappels à programmer pour [debts] (étape 7.2, D1, D2, D6).
///
/// Fonction pure. [debts] ne contient que des dettes non supprimées ; chaque
/// entrée donne la personne et le total remboursé. Une dette soldée ou sans
/// échéance ne produit rien ; un rappel dont l'heure n'est pas **strictement
/// après** [now] est écarté. Résultat trié par heure puis par dette, plafonné
/// à [limit] (les plus proches d'abord). [now] est une heure locale.
List<DueReminder> computeDueReminders(
  Iterable<({Debt debt, Person? person, Money repaid})> debts,
  DateTime now, {
  int limit = maxPendingReminders,
}) {
  final reminders = <DueReminder>[];
  for (final entry in debts) {
    final debt = entry.debt;
    final due = debt.dueDate;
    if (due == null) continue;
    if (!remaining(debt, [entry.repaid]).isPositive) continue;
    final soonDay = LocalDate.fromDateTime(
      DateTime(due.year, due.month, due.day - reminderLeadDays),
    );
    for (final (kind, day) in [
      (ReminderKind.soon, soonDay),
      (ReminderKind.today, due),
    ]) {
      final at = DateTime(day.year, day.month, day.day, reminderHour);
      if (!at.isAfter(now)) continue;
      reminders.add(
        DueReminder(
          notificationId: notificationIdFor(debt.id, kind),
          debtId: debt.id,
          kind: kind,
          direction: debt.direction,
          personName: entry.person?.name,
          at: at,
        ),
      );
    }
  }
  reminders.sort((a, b) {
    final byTime = a.at.compareTo(b.at);
    if (byTime != 0) return byTime;
    final byDebt = a.debtId.compareTo(b.debtId);
    return byDebt != 0 ? byDebt : a.kind.index.compareTo(b.kind.index);
  });
  return reminders.length > limit ? reminders.sublist(0, limit) : reminders;
}
