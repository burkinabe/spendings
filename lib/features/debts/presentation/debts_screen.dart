import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/empty_state.dart';

class DebtsScreen extends StatelessWidget {
  const DebtsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    void openPeople() => context.go(AppRoutes.people);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navDebts),
        actions: [
          // Accès aux personnes (D2 de la phase 2.1).
          IconButton(
            tooltip: l10n.peopleTitle,
            onPressed: openPeople,
            icon: const Icon(Icons.people_outline),
          ),
        ],
      ),
      body: EmptyState(
        icon: Icons.handshake_outlined,
        message: l10n.debtsEmpty,
        action: OutlinedButton.icon(
          onPressed: openPeople,
          icon: const Icon(Icons.people_outline),
          label: Text(l10n.peopleTitle),
        ),
      ),
    );
  }
}
