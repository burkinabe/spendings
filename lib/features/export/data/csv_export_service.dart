import 'dart:io';

import '../../../core/local_date.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/csv_export.dart';
import 'export_repository.dart';

/// Prépare les fichiers CSV de l'export (étape 7.3, D2, D3, D6).
///
/// Lit les données, construit les fichiers puis les écrit dans [directory]
/// (le dossier temporaire privé de l'app). Ne partage rien : c'est le rôle de
/// l'interface. Ne journalise rien : ni nom, ni montant (D7).
class CsvExportService {
  CsvExportService({
    required this.repository,
    required this.directory,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final ExportRepository repository;

  /// Dossier où écrire ; créé s'il n'existe pas.
  final Future<Directory> Function() directory;

  final DateTime Function() _now;

  /// Les fichiers qui commencent par ce préfixe sont ceux de l'export (D6).
  static const filePrefix = 'spendings-';

  /// Écrit les fichiers à partager. Liste vide s'il n'y a **rien à exporter**
  /// (D1).
  Future<List<File>> prepare(AppLocalizations l10n) async {
    final data = await repository.load();
    final files = buildCsvFiles(data, l10n, LocalDate.fromDateTime(_now()));
    if (files.isEmpty) return const [];
    final dir = await directory();
    await dir.create(recursive: true);
    final written = <File>[];
    try {
      for (final file in files) {
        written.add(
          await File('${dir.path}/${file.name}').writeAsBytes(file.bytes),
        );
      }
    } on Object {
      await delete(written);
      rethrow;
    }
    return written;
  }

  /// Supprime [files] (après le partage). Les erreurs sont ignorées : le
  /// nettoyage au lancement suivant reprendra ce qui reste (D6).
  Future<void> delete(Iterable<File> files) async {
    for (final file in files) {
      try {
        if (file.existsSync()) await file.delete();
      } on Object {
        // Rien à faire : voir [cleanUp].
      }
    }
  }

  /// Supprime les fichiers d'export oubliés dans le dossier (D6).
  Future<void> cleanUp() async {
    try {
      final dir = await directory();
      if (!dir.existsSync()) return;
      await delete([
        for (final entity in dir.listSync())
          if (entity is File &&
              entity.uri.pathSegments.last.startsWith(filePrefix) &&
              entity.path.endsWith('.csv'))
            entity,
      ]);
    } on Object {
      // Silencieux.
    }
  }
}
