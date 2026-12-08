import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/clock.dart';

import 'csv_export_service.dart';
import 'export_repository.dart';

/// Ce qui s'est passé à la fermeture de la feuille de partage (D6).
enum ShareOutcome {
  /// Une destination a été choisie : elle peut encore lire les fichiers.
  shared,

  /// La feuille a été fermée sans rien choisir.
  dismissed,

  /// Le système n'a pas pu ouvrir la feuille de partage.
  unavailable,
}

/// Ouvre la feuille de partage du système (étape 7.3, D6).
///
/// Interface mince, remplaçable par une fausse implémentation en test.
abstract interface class FileSharer {
  Future<ShareOutcome> share(List<File> files);
}

/// Adaptateur de `share_plus`.
class SharePlusFileSharer implements FileSharer {
  const SharePlusFileSharer();

  @override
  Future<ShareOutcome> share(List<File> files) async {
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [
          for (final file in files) XFile(file.path, mimeType: 'text/csv'),
        ],
      ),
    );
    return switch (result.status) {
      ShareResultStatus.success => ShareOutcome.shared,
      ShareResultStatus.dismissed => ShareOutcome.dismissed,
      ShareResultStatus.unavailable => ShareOutcome.unavailable,
    };
  }
}

final fileSharerProvider = Provider<FileSharer>(
  (ref) => const SharePlusFileSharer(),
);

/// Dossier privé où l'export écrit ses fichiers (D6) : dans le dossier
/// temporaire de l'app, qu'aucune autre app ne peut lister.
final exportDirectoryProvider = Provider<Future<Directory> Function()>(
  (ref) => () async {
    final temporary = await getTemporaryDirectory();
    return Directory('${temporary.path}/export');
  },
);

final csvExportServiceProvider = Provider<CsvExportService>(
  (ref) => CsvExportService(
    repository: ref.watch(exportRepositoryProvider),
    directory: ref.watch(exportDirectoryProvider),
    now: ref.watch(clockProvider),
  ),
);
