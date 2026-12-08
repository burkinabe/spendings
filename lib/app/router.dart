import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/categories/domain/category.dart';
import '../features/categories/presentation/categories_screen.dart';
import '../features/categories/presentation/category_form_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/debts/domain/debt.dart';
import '../features/debts/presentation/debt_detail_screen.dart';
import '../features/debts/presentation/debt_form_screen.dart';
import '../features/debts/presentation/debts_screen.dart';
import '../features/debts/presentation/repayment_form_screen.dart';
import '../features/mobile_money/data/mobile_money_sms_providers.dart';
import '../features/mobile_money/presentation/mobile_money_sms_screen.dart';
import '../features/mobile_money/presentation/sms_history_import_screen.dart';
import '../features/mobile_money/presentation/sms_inbox_screen.dart';
import '../features/mobile_money/presentation/sms_paste_screen.dart';
import '../features/people/presentation/people_screen.dart';
import '../features/people/presentation/person_detail_screen.dart';
import '../features/people/presentation/person_form_screen.dart';
import '../features/search/presentation/search_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/transactions/domain/transaction.dart';
import '../features/transactions/presentation/transaction_form_screen.dart';
import '../features/transactions/presentation/transactions_screen.dart';
import 'home_shell.dart';

/// Chemins des routes de premier niveau (un par onglet).
abstract final class AppRoutes {
  static const dashboard = '/';
  static const transactions = '/transactions';
  static const debts = '/debts';
  static const settings = '/settings';

  static const newTransactionSegment = 'new';
  static const newTransaction = '$transactions/$newTransactionSegment';

  /// Formulaire ouvert sur Revenu (D3 de la phase 1.4).
  static const newIncome = '$newTransaction?type=income';

  static const editTransactionSegment = ':id/edit';

  /// Modification de la transaction [id] (D1 de la phase 1.5).
  static String editTransaction(String id) => '$transactions/$id/edit';

  static const smsInboxSegment = 'inbox';

  /// Boîte « À valider » (D1 de la phase 4.5).
  static const smsInbox = '$transactions/$smsInboxSegment';

  static const smsPasteSegment = 'paste';

  /// Coller un SMS (D9 de la phase 4.5).
  static const smsPaste = '$smsInbox/$smsPasteSegment';

  /// Nouvelle dette ou créance (D4 de la phase 2.2).
  static const newDebt = '$debts/new';

  /// Nouvelle dette avec le sens [direction] préselectionné (D8 de la
  /// phase 2.3).
  static String newDebtWith(DebtDirection direction) =>
      '$newDebt?direction=${direction.sqlName}';

  /// Remboursement de la dette [id] (D3 de la phase 2.4).
  static String repayDebt(String id) => '$debts/$id/repay';

  /// Détail de la dette [id] (D1 de la phase 2.6).
  static String debtDetail(String id) => '$debts/$id';

  /// Modification de la dette [id] (D6 de la phase 2.6).
  static String editDebt(String id) => '$debts/$id/edit';

  static const peopleSegment = 'people';
  static const people = '$debts/$peopleSegment';

  /// Ajout d'une personne (D4 de la phase 2.1).
  static const newPerson = '$people/new';

  /// Modification de la personne [id].
  static String editPerson(String id) => '$people/$id/edit';

  /// Détail de la personne [id] (D6 de la phase 2.7).
  static String personDetail(String id) => '$people/$id';

  /// Explication et activation de la lecture des SMS (D3 de la phase 4.6).
  /// Route de premier niveau : s'empile au-dessus de n'importe quel onglet
  /// (Réglages ou boîte « À valider »).
  static const mobileMoneySms = '/mobile-money-sms';

  /// Recherche globale (étape 7.1), au-dessus des onglets.
  static const search = '/search';

  /// Import des anciens SMS (D2 de la phase 4.8), premier niveau lui aussi.
  static const smsHistoryImport = '/mobile-money-sms/import';

  /// Même écran, import des 30 derniers jours lancé aussitôt (D3).
  static const smsHistoryImportNow = '$smsHistoryImport?start=now';

  static const categoriesSegment = 'categories';
  static const categories = '$settings/$categoriesSegment';

  /// Création d'une catégorie (D6 de la phase 1.7).
  static const newCategory = '$categories/new';

  /// Modification de la catégorie [id].
  static String editCategory(String id) => '$categories/$id/edit';
}

final routerProvider = Provider<GoRouter>((ref) {
  // Navigateur racine : les écrans plein écran (formulaires) s'y empilent,
  // au-dessus de la barre d'onglets.
  final rootNavigatorKey = GlobalKey<NavigatorState>();
  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.dashboard,
    routes: [
      GoRoute(
        path: AppRoutes.search,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SearchScreen(),
      ),
      GoRoute(
        path: AppRoutes.mobileMoneySms,
        parentNavigatorKey: rootNavigatorKey,
        // Hors Android : rien à activer (D8 de la phase 4.6).
        redirect: (context, state) => ref.read(mobileMoneySmsAvailableProvider)
            ? null
            : AppRoutes.settings,
        builder: (context, state) => const MobileMoneySmsScreen(),
      ),
      GoRoute(
        path: AppRoutes.smsHistoryImport,
        parentNavigatorKey: rootNavigatorKey,
        redirect: (context, state) => ref.read(mobileMoneySmsAvailableProvider)
            ? null
            : AppRoutes.settings,
        builder: (context, state) => SmsHistoryImportScreen(
          startImmediately: state.uri.queryParameters['start'] == 'now',
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            HomeShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.dashboard,
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.transactions,
                builder: (context, state) => const TransactionsScreen(),
                routes: [
                  GoRoute(
                    path: AppRoutes.newTransactionSegment,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => TransactionFormScreen(
                      // Type inconnu ou absent : dépense.
                      initialType:
                          state.uri.queryParameters['type'] ==
                              TransactionType.income.name
                          ? TransactionType.income
                          : TransactionType.expense,
                    ),
                  ),
                  GoRoute(
                    path: AppRoutes.editTransactionSegment,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => TransactionFormScreen(
                      transactionId: state.pathParameters['id'],
                    ),
                  ),
                  GoRoute(
                    path: AppRoutes.smsInboxSegment,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const SmsInboxScreen(),
                    routes: [
                      GoRoute(
                        path: AppRoutes.smsPasteSegment,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) => const SmsPasteScreen(),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.debts,
                builder: (context, state) => const DebtsScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => DebtFormScreen(
                      // Sens inconnu ou absent : « Je dois ».
                      initialDirection:
                          state.uri.queryParameters['direction'] ==
                              DebtDirection.owedToMe.sqlName
                          ? DebtDirection.owedToMe
                          : DebtDirection.iOwe,
                    ),
                  ),
                  GoRoute(
                    path: AppRoutes.peopleSegment,
                    builder: (context, state) => const PeopleScreen(),
                    routes: [
                      GoRoute(
                        path: 'new',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) => const PersonFormScreen(),
                      ),
                      GoRoute(
                        path: ':id/edit',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) => PersonFormScreen(
                          personId: state.pathParameters['id'],
                        ),
                      ),
                      // Après « new » : « :id » ne doit pas l'avaler.
                      GoRoute(
                        path: ':id',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) => PersonDetailScreen(
                          personId: state.pathParameters['id']!,
                        ),
                      ),
                    ],
                  ),
                  // Après « people » : « :id » ne doit pas l'avaler.
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) =>
                        DebtDetailScreen(debtId: state.pathParameters['id']!),
                    routes: [
                      GoRoute(
                        path: 'repay',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) => RepaymentFormScreen(
                          debtId: state.pathParameters['id']!,
                        ),
                      ),
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) =>
                            DebtFormScreen(debtId: state.pathParameters['id']),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                builder: (context, state) => const SettingsScreen(),
                routes: [
                  GoRoute(
                    path: AppRoutes.categoriesSegment,
                    builder: (context, state) => const CategoriesScreen(),
                    routes: [
                      GoRoute(
                        path: 'new',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) => CategoryFormScreen(
                          initialType:
                              state.uri.queryParameters['type'] ==
                                  CategoryType.income.name
                              ? CategoryType.income
                              : CategoryType.expense,
                        ),
                      ),
                      GoRoute(
                        path: ':id/edit',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) => CategoryFormScreen(
                          categoryId: state.pathParameters['id'],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
