import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'features/export/data/file_sharer.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();
  // Fichiers d'un export précédent oubliés dans le dossier privé (étape 7.3).
  unawaited(container.read(csvExportServiceProvider).cleanUp());
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const SpendingsApp(),
    ),
  );
}
