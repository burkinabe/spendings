import 'dart:typed_data';

import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../../l10n/app_localizations.dart';
import '../../debts/data/debt_repository.dart'
    show DebtWithPerson, DebtWithPersonRemaining;
import '../../debts/domain/debt.dart';
import '../../debts/domain/debt_status.dart';
import '../../debts/domain/repayment.dart';
import '../../search/domain/search_results.dart';
import '../../transactions/domain/transaction.dart';
import 'csv.dart';

/// Un fichier CSV prêt à écrire (étape 7.3, D2).
final class CsvFile {
  const CsvFile({required this.name, required this.bytes});

  /// Nom du fichier, date du jour comprise.
  final String name;

  /// Contenu : UTF-8 avec BOM (D4).
  final Uint8List bytes;
}

/// Les fichiers CSV de l'export (étape 7.3, D2 à D5).
///
/// Fonction pure : [data] ne contient que des lignes actives (D3). Les
/// en-têtes, les valeurs et les noms de fichiers suivent [l10n] ; [today] date
/// les noms et sert au statut des dettes. Un fichier sans ligne est omis.
/// Ne journalise rien.
List<CsvFile> buildCsvFiles(
  SearchData data,
  AppLocalizations l10n,
  LocalDate today,
) {
  String name(String kind) => 'spendings-$kind-${today.toIso()}.csv';
  CsvFile file(String kind, List<String> header, List<List<Object?>> rows) =>
      CsvFile(name: name(kind), bytes: csvBytes(csvDocument(header, rows)));

  final transactions = _transactionRows(data, l10n);
  final debts = _debtRows(data, l10n, today);
  final repayments = _repaymentRows(data, l10n);
  return [
    if (transactions.isNotEmpty)
      file(l10n.exportFileTransactions, [
        l10n.exportHeaderDate,
        l10n.exportHeaderType,
        l10n.exportHeaderAmount,
        l10n.exportHeaderCurrency,
        l10n.exportHeaderCategory,
        l10n.exportHeaderNote,
        l10n.exportHeaderSource,
      ], transactions),
    if (debts.isNotEmpty)
      file(l10n.exportFileDebts, [
        l10n.exportHeaderDirection,
        l10n.exportHeaderPerson,
        l10n.exportHeaderInitialAmount,
        l10n.exportHeaderRepaid,
        l10n.exportHeaderRemaining,
        l10n.exportHeaderCurrency,
        l10n.exportHeaderDate,
        l10n.exportHeaderDueDate,
        l10n.exportHeaderStatus,
        l10n.exportHeaderNote,
      ], debts),
    if (repayments.isNotEmpty)
      file(l10n.exportFileRepayments, [
        l10n.exportHeaderDate,
        l10n.exportHeaderPerson,
        l10n.exportHeaderDirection,
        l10n.exportHeaderAmount,
        l10n.exportHeaderCurrency,
        l10n.exportHeaderNote,
        l10n.exportHeaderDebtDate,
      ], repayments),
  ];
}

CsvRawCell _amount(Money money) =>
    CsvRawCell(csvAmount(money.minorUnits, money.currency));

CsvRawCell _date(LocalDate? date) => CsvRawCell(date?.toIso() ?? '');

String _direction(AppLocalizations l10n, DebtDirection direction) =>
    switch (direction) {
      DebtDirection.iOwe => l10n.debtDirectionIOwe,
      DebtDirection.owedToMe => l10n.debtDirectionOwedToMe,
    };

/// Date décroissante, puis identifiant : ordre stable (D2).
int _newestFirst(LocalDate aDate, String aId, LocalDate bDate, String bId) {
  final byDate = bDate.compareTo(aDate);
  return byDate != 0 ? byDate : aId.compareTo(bId);
}

List<List<Object?>> _transactionRows(SearchData data, AppLocalizations l10n) {
  final entries = [...data.transactions]
    ..sort(
      (a, b) => _newestFirst(
        a.transaction.date,
        a.transaction.id,
        b.transaction.date,
        b.transaction.id,
      ),
    );
  return [
    for (final TransactionWithCategory entry in entries)
      [
        _date(entry.transaction.date),
        switch (entry.transaction.type) {
          TransactionType.expense => l10n.transactionFormTypeExpense,
          TransactionType.income => l10n.transactionFormTypeIncome,
        },
        _amount(entry.transaction.amount),
        entry.transaction.amount.currency.code,
        entry.category?.displayName(l10n),
        entry.transaction.note,
        switch (entry.transaction.source) {
          TransactionSource.manual => l10n.exportSourceManual,
          TransactionSource.sms => l10n.exportSourceSms,
        },
      ],
  ];
}

List<List<Object?>> _debtRows(
  SearchData data,
  AppLocalizations l10n,
  LocalDate today,
) {
  final entries = [...data.debts]
    ..sort(
      (a, b) => _newestFirst(a.debt.date, a.debt.id, b.debt.date, b.debt.id),
    );
  return [
    for (final DebtWithPerson entry in entries)
      [
        _direction(l10n, entry.debt.direction),
        entry.person?.name,
        _amount(entry.debt.amount),
        _amount(entry.repaid),
        // Un trop-perçu n'est pas un reste négatif : 0 (D2).
        _amount(_nonNegative(entry.rest)),
        entry.debt.amount.currency.code,
        _date(entry.debt.date),
        _date(entry.debt.dueDate),
        switch (entry.statusOn(today)) {
          DebtStatus.ongoing => l10n.debtStatusOngoing,
          DebtStatus.partiallyRepaid => l10n.debtStatusPartial,
          DebtStatus.overdue => l10n.debtStatusOverdue,
          DebtStatus.settled => l10n.debtStatusSettled,
        },
        entry.debt.note,
      ],
  ];
}

Money _nonNegative(Money money) =>
    money.minorUnits < 0 ? Money(0, money.currency) : money;

List<List<Object?>> _repaymentRows(SearchData data, AppLocalizations l10n) {
  final debts = {for (final entry in data.debts) entry.debt.id: entry};
  // Un remboursement dont la dette est supprimée est ignoré (D3).
  final entries =
      [
        for (final Repayment repayment in data.repayments)
          if (debts[repayment.debtId] != null)
            (repayment: repayment, debt: debts[repayment.debtId]!),
      ]..sort(
        (a, b) => _newestFirst(
          a.repayment.date,
          a.repayment.id,
          b.repayment.date,
          b.repayment.id,
        ),
      );
  return [
    for (final entry in entries)
      [
        _date(entry.repayment.date),
        entry.debt.person?.name,
        _direction(l10n, entry.debt.debt.direction),
        _amount(entry.repayment.amount),
        entry.repayment.amount.currency.code,
        entry.repayment.note,
        _date(entry.debt.debt.date),
      ],
  ];
}
