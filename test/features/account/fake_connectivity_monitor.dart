import 'dart:async';

import 'package:spendings/features/account/data/connectivity_monitor.dart';

/// Faux suivi du réseau : le test émet lui-même les changements.
class FakeConnectivityMonitor implements ConnectivityMonitor {
  final _controller = StreamController<bool>.broadcast();

  void emit({required bool online}) => _controller.add(online);

  @override
  Stream<bool> get onlineChanges => _controller.stream;
}
