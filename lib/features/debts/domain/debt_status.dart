import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import 'debt.dart';
import 'debt_totals.dart';

/// Statut d'une dette ou d'une créance, **calculé, jamais stocké**
/// (D1 de la phase 2.5).
enum DebtStatus { ongoing, partiallyRepaid, overdue, settled }

/// Statut de [debt] remboursée de [repaid] (remboursements non supprimés),
/// au jour [today] (D2 et D3 de la phase 2.5) :
///
/// 1. **soldée** si le reste est nul ou négatif ;
/// 2. sinon **en retard** si l'échéance est passée (à partir du lendemain) ;
/// 3. sinon **partiellement remboursée** si quelque chose a été remboursé ;
/// 4. sinon **en cours**.
DebtStatus debtStatus(Debt debt, Money repaid, LocalDate today) {
  if (!remaining(debt, [repaid]).isPositive) return DebtStatus.settled;
  if (debt.dueDate case final due? when today.isAfter(due)) {
    return DebtStatus.overdue;
  }
  if (repaid.isPositive) return DebtStatus.partiallyRepaid;
  return DebtStatus.ongoing;
}
