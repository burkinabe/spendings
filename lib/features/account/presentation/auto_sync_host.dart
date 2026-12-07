import 'dart:async';

import 'package:drift/drift.dart' show TableUpdate, TableUpdateQuery;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/database_providers.dart';
import '../data/auto_sync_coordinator.dart';
import '../data/connectivity_monitor.dart';
import '../data/drive_providers.dart';

/// Hôte de la synchro automatique (étape 6.7, D1 et D6), placé à la racine de
/// l'app : transmet au coordinateur le retour au premier plan, le retour du
/// réseau et les modifications des cinq tables synchronisées.
///
/// Sans compte, avant la première synchro ou interrupteur coupé, il n'écoute
/// rien et ne fait rien. N'affiche rien : il enveloppe seulement [child].
class AutoSyncHost extends ConsumerStatefulWidget {
  const AutoSyncHost({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<AutoSyncHost> createState() => _AutoSyncHostState();
}

class _AutoSyncHostState extends ConsumerState<AutoSyncHost>
    with WidgetsBindingObserver {
  StreamSubscription<bool>? _network;
  StreamSubscription<Set<TableUpdate>>? _tables;
  bool _online = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual(
      autoSyncActiveProvider,
      (_, active) => _apply(active),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopListening();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(autoSyncCoordinatorProvider).onResumed();
    }
  }

  void _apply(bool active) {
    final coordinator = ref.read(autoSyncCoordinatorProvider);
    if (active) {
      _startListening(coordinator);
    } else {
      _stopListening();
    }
    coordinator.enabled = active;
  }

  void _startListening(AutoSyncCoordinator coordinator) {
    if (_tables != null) return;
    final db = ref.read(appDatabaseProvider);
    _tables = db
        .tableUpdates(
          TableUpdateQuery.onAllTables([
            db.categories,
            db.people,
            db.transactions,
            db.debts,
            db.repayments,
          ]),
        )
        .listen((_) => coordinator.onLocalChange());
    _network = ref.read(connectivityMonitorProvider).onlineChanges.listen((
      online,
    ) {
      if (online && !_online) coordinator.onNetworkRestored();
      _online = online;
    }, onError: (Object _) {});
  }

  void _stopListening() {
    unawaited(_tables?.cancel());
    unawaited(_network?.cancel());
    _tables = _network = null;
    _online = true;
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
