import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/empty_state.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.navSettings)),
      body: EmptyState(
        icon: Icons.settings_outlined,
        message: context.l10n.settingsEmpty,
      ),
    );
  }
}
