import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/data/repayment_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/debts/presentation/debts_screen.dart';
import 'package:spendings/features/people/data/person_repository.dart';

import '../../helpers.dart';

/// Les lignes de dettes tiennent sur un écran étroit (360 dp, courant sur
/// les téléphones Android d'entrée de gamme), même avec un grand texte.
///
/// La police des tests dessine chaque caractère aussi large que la taille
/// du texte, environ deux fois plus large que Roboto : sans débordement
/// ici, il n'y en a pas sur un vrai téléphone avec le texte agrandi jusque
/// vers 180 %. (Vérifié aussi avec Roboto à 150 % et 200 %.)
void main() {
  for (final locale in ['fr', 'en']) {
    testWidgets('360 dp, $locale', (tester) async {
      tester.view
        ..devicePixelRatio = 3
        ..physicalSize = const Size(
          1080,
          3600,
        ); // 360 dp de large, assez haut pour les trois lignes
      addTearDown(tester.view.reset);

      final db = await pumpApp(tester, locale: Locale(locale));
      final person = await PersonRepository(
        db,
        () => testNow,
      ).add(name: 'Abdoulaye Ouédraogo');
      final debts = DebtRepository(db, () => testNow);
      Future<Debt> add(int minor, int day, {LocalDate? due}) => debts.add(
        direction: DebtDirection.iOwe,
        personId: person.id,
        amount: Money(minor, Currency.xof),
        date: LocalDate(2026, 11, day),
        dueDate: due,
      );
      // Un statut de chaque sorte, avec de grands montants.
      await add(1500000, 1, due: LocalDate(2026, 11, 10)); // en retard
      await add(250000, 20, due: LocalDate(2026, 12, 15)); // en cours
      final partial = await add(900000, 5);
      await RepaymentRepository(db, () => testNow).add(
        debtId: partial.id,
        amount: Money(100000, Currency.xof),
        date: LocalDate(2026, 11, 6),
      );

      await tapTab(tester, Icons.handshake_outlined);

      expect(find.byType(DebtTile), findsNWidgets(3));
      // Un débordement de mise en page fait échouer le test.
      expect(tester.takeException(), isNull);
    });
  }
}
