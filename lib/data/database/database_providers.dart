import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';

/// Base locale unique de l'application ; remplacée par une base en mémoire
/// dans les tests (`appDatabaseProvider.overrideWithValue(...)`).
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase.open();
  ref.onDispose(database.close);
  return database;
});

/// Identifiant stable de cet appareil (voir [AppDatabase.deviceId]).
final deviceIdProvider = FutureProvider<String>(
  (ref) => ref.watch(appDatabaseProvider).deviceId(),
);
