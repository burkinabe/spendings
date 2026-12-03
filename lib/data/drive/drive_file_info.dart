/// Métadonnées d'un fichier de `appDataFolder` (D2 de l'étape 6.1).
class DriveFileInfo {
  const DriveFileInfo({
    required this.id,
    required this.name,
    required this.modifiedTime,
    required this.version,
    required this.size,
  });

  /// Identifiant Drive du fichier.
  final String id;

  final String name;

  /// Dernière modification, en UTC.
  final DateTime modifiedTime;

  /// Numéro de version Drive : entier qui augmente à chaque modification du
  /// fichier. Sert de verrou optimiste (D2).
  final int version;

  /// Taille du contenu, en octets.
  final int size;

  @override
  bool operator ==(Object other) =>
      other is DriveFileInfo &&
      other.id == id &&
      other.name == name &&
      other.modifiedTime == modifiedTime &&
      other.version == version &&
      other.size == size;

  @override
  int get hashCode => Object.hash(id, name, modifiedTime, version, size);

  @override
  String toString() => 'DriveFileInfo($name, version $version, $size octets)';
}
