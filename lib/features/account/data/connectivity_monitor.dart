import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Suit la connexion réseau de l'appareil (étape 6.7, D1) : un flux qui émet
/// `true` quand une connexion est disponible, `false` quand il n'y en a plus.
/// Un faux le remplace dans les tests.
abstract interface class ConnectivityMonitor {
  Stream<bool> get onlineChanges;
}

class PluginConnectivityMonitor implements ConnectivityMonitor {
  @override
  Stream<bool> get onlineChanges => Connectivity().onConnectivityChanged.map(
    (results) => results.any((result) => result != ConnectivityResult.none),
  );
}

final connectivityMonitorProvider = Provider<ConnectivityMonitor>(
  (ref) => PluginConnectivityMonitor(),
);
