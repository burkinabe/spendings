import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/empty_state.dart';

class TransactionsScreen extends StatelessWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.navTransactions)),
      body: EmptyState(
        icon: Icons.receipt_long_outlined,
        message: context.l10n.transactionsEmpty,
      ),
    );
  }
}
