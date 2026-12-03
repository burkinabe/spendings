/// Métadonnées d'un fichier de `appDataFolder` (D2 de l'étape 6.1).
class DriveFileInfo {
  const DriveFileInfo({
    required this.id,
    required this.name,
    required this.modifiedTime,
    required this.revision,
    required this.size,
  });

  /// Identifiant Drive du fichier.
  final String id;

  final String name;

  /// Dernière modification, en UTC.
  final DateTime modifiedTime;

  /// Identifiant de la révision courante du contenu (`headRevisionId`) : il
  /// change à chaque envoi de contenu et **seulement** alors. Sert de verrou
  /// optimiste. Le champ `version` de Drive est écarté : il augmente aussi
  /// tout seul après un envoi (constaté à l'essai réel de l'étape 6.3).
  final String revision;

  /// Taille du contenu, en octets.
  final int size;

  @override
  bool operator ==(Object other) =>
      other is DriveFileInfo &&
      other.id == id &&
      other.name == name &&
      other.modifiedTime == modifiedTime &&
      other.revision == revision &&
      other.size == size;

  @override
  int get hashCode => Object.hash(id, name, modifiedTime, revision, size);

  @override
  String toString() => 'DriveFileInfo($name, révision $revision, $size octets)';
}
