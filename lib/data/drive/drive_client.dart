import 'dart:typed_data';

import 'drive_file_info.dart';

/// Nom du dossier caché de l'app dans Drive (scope `drive.appdata`).
const driveAppDataFolder = 'appDataFolder';

/// Client Drive restreint à `appDataFolder` (D1 de l'étape 6.1). Toutes les
/// méthodes lèvent `DriveException` en cas d'échec. Remplacé par
/// `FakeDriveClient` dans les tests.
abstract interface class DriveClient {
  /// Fichier de ce [name] dans `appDataFolder`, ou `null` s'il n'existe pas.
  /// Si plusieurs fichiers portent ce nom, le plus récemment modifié.
  Future<DriveFileInfo?> findByName(String name);

  /// Contenu du fichier [fileId]. `DriveFailure.notFound` s'il n'existe pas.
  Future<Uint8List> read(String fileId);

  /// Crée un fichier [name] dans `appDataFolder` avec [bytes].
  Future<DriveFileInfo> create(
    String name,
    Uint8List bytes, {
    String mimeType = 'application/json',
  });

  /// Remplace le contenu du fichier [fileId].
  ///
  /// Si [expectedRevision] est donnée et que la révision distante est
  /// différente, lève `DriveFailure.modifiedElsewhere` sans rien écrire (D2).
  Future<DriveFileInfo> update(
    String fileId,
    Uint8List bytes, {
    String? expectedRevision,
  });

  /// Supprime le fichier [fileId]. `DriveFailure.notFound` s'il n'existe pas.
  Future<void> delete(String fileId);
}
