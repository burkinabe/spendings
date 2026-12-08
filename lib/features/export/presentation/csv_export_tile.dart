import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../data/file_sharer.dart';

/// Tuile « Exporter en CSV » des Réglages (étape 7.3, D1, D6).
///
/// Un toucher écrit les fichiers dans le dossier privé de l'app, puis ouvre la
/// feuille de partage du système. Base vide : message, aucun partage. Une
/// erreur affiche un message générique, sans détail ni contenu.
class CsvExportTile extends ConsumerStatefulWidget {
  const CsvExportTile({super.key});

  @override
  ConsumerState<CsvExportTile> createState() => _CsvExportTileState();
}

class _CsvExportTileState extends ConsumerState<CsvExportTile> {
  bool _busy = false;

  Future<void> _export() async {
    if (_busy) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(csvExportServiceProvider);
    final sharer = ref.read(fileSharerProvider);
    setState(() => _busy = true);
    String? message;
    var files = <File>[];
    try {
      // Les fichiers d'un export précédent ne servent plus.
      await service.cleanUp();
      files = await service.prepare(l10n);
      if (files.isEmpty) {
        message = l10n.exportEmpty;
      } else {
        final outcome = await sharer.share(files);
        // Feuille fermée sans destination : personne ne lira les fichiers.
        // Sinon la destination choisie peut encore les lire : ils restent
        // dans le dossier privé jusqu'au prochain export ou lancement (D6).
        if (outcome == ShareOutcome.dismissed) await service.delete(files);
        if (outcome == ShareOutcome.unavailable) {
          await service.delete(files);
          message = l10n.exportError;
        }
      }
    } on Object {
      message = l10n.exportError;
      await service.delete(files);
    }
    if (mounted) setState(() => _busy = false);
    if (message != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListTile(
      key: const Key('csvExportTile'),
      leading: const Icon(Icons.file_download_outlined),
      title: Text(l10n.exportTitle),
      subtitle: Text(l10n.exportSubtitle),
      trailing: _busy
          ? const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : null,
      enabled: !_busy,
      onTap: _export,
    );
  }
}
