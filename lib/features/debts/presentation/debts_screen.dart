import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/empty_state.dart';

class DebtsScreen extends StatelessWidget {
  const DebtsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.navDebts)),
      body: EmptyState(
        icon: Icons.handshake_outlined,
        message: context.l10n.debtsEmpty,
      ),
    );
  }
}
