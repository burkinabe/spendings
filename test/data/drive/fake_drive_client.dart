import 'dart:typed_data';

import 'package:spendings/data/drive/drive_client.dart';
import 'package:spendings/data/drive/drive_exception.dart';
import 'package:spendings/data/drive/drive_file_info.dart';

class _Entry {
  _Entry(this.id, this.name, this.bytes, this.version, this.modifiedTime);

  final String id;
  String name;
  Uint8List bytes;
  int version;
  DateTime modifiedTime;

  DriveFileInfo get info => DriveFileInfo(
    id: id,
    name: name,
    modifiedTime: modifiedTime,
    version: version,
    size: bytes.length,
  );
}

/// Faux `appDataFolder` en mémoire pour les tests (D6 de l'étape 6.1) :
/// versions, « modifié ailleurs », échec sur demande, comptage des appels.
class FakeDriveClient implements DriveClient {
  FakeDriveClient({DateTime Function()? clock})
    : _clock = clock ?? (() => DateTime.utc(2026, 12, 3, 10));

  final DateTime Function() _clock;
  final _entries = <String, _Entry>{};
  int _nextId = 1;

  /// Si non nul, la prochaine opération échoue avec cette cause, puis le
  /// faux redevient normal.
  DriveFailure? failNext;

  /// Si non nul, toutes les opérations échouent avec cette cause.
  DriveFailure? failAlways;

  /// Nombre d'appels, tous types confondus.
  int calls = 0;

  /// Nombre de fichiers présents.
  int get fileCount => _entries.length;

  /// Contenu courant du fichier [fileId], sans passer par le client.
  Uint8List? bytesOf(String fileId) => _entries[fileId]?.bytes;

  /// Simule une modification faite par un autre appareil : change le contenu
  /// et augmente la version.
  void modifyExternally(String fileId, Uint8List bytes) {
    final entry = _entries[fileId]!;
    entry
      ..bytes = bytes
      ..version += 1
      ..modifiedTime = _clock();
  }

  void _enter() {
    calls++;
    final always = failAlways;
    if (always != null) throw DriveException(always);
    final next = failNext;
    if (next != null) {
      failNext = null;
      throw DriveException(next);
    }
  }

  _Entry _find(String fileId) {
    final entry = _entries[fileId];
    if (entry == null) throw const DriveException(DriveFailure.notFound);
    return entry;
  }

  @override
  Future<DriveFileInfo?> findByName(String name) async {
    _enter();
    final matches = _entries.values.where((e) => e.name == name).toList()
      ..sort((a, b) => b.modifiedTime.compareTo(a.modifiedTime));
    return matches.isEmpty ? null : matches.first.info;
  }

  @override
  Future<Uint8List> read(String fileId) async {
    _enter();
    return Uint8List.fromList(_find(fileId).bytes);
  }

  @override
  Future<DriveFileInfo> create(
    String name,
    Uint8List bytes, {
    String mimeType = 'application/json',
  }) async {
    _enter();
    final entry = _Entry(
      'fake-${_nextId++}',
      name,
      Uint8List.fromList(bytes),
      1,
      _clock(),
    );
    _entries[entry.id] = entry;
    return entry.info;
  }

  @override
  Future<DriveFileInfo> update(
    String fileId,
    Uint8List bytes, {
    int? expectedVersion,
  }) async {
    _enter();
    final entry = _find(fileId);
    if (expectedVersion != null && entry.version != expectedVersion) {
      throw const DriveException(DriveFailure.modifiedElsewhere);
    }
    entry
      ..bytes = Uint8List.fromList(bytes)
      ..version += 1
      ..modifiedTime = _clock();
    return entry.info;
  }

  @override
  Future<void> delete(String fileId) async {
    _enter();
    _find(fileId);
    _entries.remove(fileId);
  }
}
