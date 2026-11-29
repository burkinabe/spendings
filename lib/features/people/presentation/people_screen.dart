import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/empty_state.dart';
import '../../categories/presentation/category_icons.dart';
import '../../debts/data/debt_repository.dart';
import '../data/person_repository.dart';
import '../domain/person.dart';
import 'person_balance_text.dart';
import 'person_form_screen.dart';

/// Liste des personnes, triée par nom ; « + » pour ajouter, toucher une
/// ligne pour modifier (D3 de la phase 2.1).
class PeopleScreen extends ConsumerStatefulWidget {
  const PeopleScreen({super.key});

  @override
  ConsumerState<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends ConsumerState<PeopleScreen> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final people = ref.watch(peopleProvider);
    // Soldes en direct ; une personne sans dette est quitte (D5, D8).
    final balances = ref.watch(personBalancesProvider).value ?? const {};
    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.peopleTitle)),
        floatingActionButton: FloatingActionButton(
          tooltip: l10n.peopleAdd,
          onPressed: _add,
          child: const Icon(Icons.person_add_alt_1),
        ),
        body: switch (people) {
          AsyncData(value: []) => EmptyState(
            icon: Icons.people_outline,
            message: l10n.peopleEmpty,
            action: FilledButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.person_add_alt_1),
              label: Text(l10n.peopleAdd),
            ),
          ),
          AsyncData(:final value) => ListView(
            // Laisse le bouton « + » sous la dernière ligne.
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              for (final person in value)
                PersonTile(
                  person,
                  balance: balances[person.id] ?? const [],
                  // Toucher ouvre le détail de la personne (D5).
                  onTap: () => _open(AppRoutes.personDetail(person.id)),
                ),
            ],
          ),
          AsyncError() => Center(child: Text(l10n.peopleLoadError)),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }

  void _add() => _open(AppRoutes.newPerson);

  Future<void> _open(String location) async {
    final result = await context.push<PersonFormResult>(location);
    if (!mounted) return;
    final l10n = context.l10n;
    switch (result) {
      case PersonAdded():
        _show(l10n.peopleAdded);
      case PersonUpdated():
        _show(l10n.peopleUpdated);
      case PersonDeleted(:final id):
        _showDeleted(id);
      case PersonGone():
        _show(l10n.peopleGone);
      case null:
        break;
    }
  }

  void _show(String message) {
    _messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// « Personne supprimée » avec « Annuler » pendant 5 s (D8).
  void _showDeleted(String id) {
    final l10n = context.l10n;
    _messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.peopleDeleted),
          duration: const Duration(seconds: 5),
          persist: false,
          action: SnackBarAction(
            label: l10n.peopleUndo,
            onPressed: () => ref.read(personRepositoryProvider).restore(id),
          ),
        ),
      );
  }
}

/// Couleur stable d'une personne, déduite de son `id` (palette des
/// catégories, lisible avec du texte blanc).
Color personColor(String id) {
  final hash = id.codeUnits.fold(0, (sum, unit) => (sum * 31 + unit) & 0xFFFF);
  return Color(CategoryColors.palette[hash % CategoryColors.palette.length]);
}

/// Ligne d'une personne : pastille d'initiales, nom, et en sous-titre son
/// solde net si [balance] est donné (D5 de la phase 2.7), sinon son
/// téléphone.
class PersonTile extends StatelessWidget {
  const PersonTile(this.person, {super.key, this.onTap, this.balance});

  final Person person;
  final VoidCallback? onTap;

  /// Solde net par devise ; vide : quitte.
  final List<Money>? balance;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: ExcludeSemantics(
        child: CircleAvatar(
          backgroundColor: personColor(person.id),
          foregroundColor: Colors.white,
          child: Text(personInitials(person.name)),
        ),
      ),
      title: Text(person.name),
      subtitle: switch (balance) {
        final balance? => PersonBalanceText(balance),
        null => person.phone == null ? null : Text(person.phone!),
      },
      onTap: onTap,
    );
  }
}
