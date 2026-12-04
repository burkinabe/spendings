import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import 'drive_access.dart';
import 'drive_client.dart';
import 'drive_exception.dart';
import 'drive_file_info.dart';

/// Champs demandés à Drive : le strict nécessaire (D2 de l'étape 6.1).
const _fileFields = 'id,name,modifiedTime,headRevisionId,size';

/// Traduit une erreur HTTP ou réseau en [DriveException] (D5 de l'étape
/// 6.1). Aucun texte brut de l'API n'est conservé.
DriveException driveExceptionFromError(Object error) {
  if (error is DriveException) return error;
  if (error is drive.DetailedApiRequestError) {
    return DriveException(_failureOfStatus(error));
  }
  if (error is drive.ApiRequestError) {
    return const DriveException(DriveFailure.other);
  }
  if (error is SocketException ||
      error is http.ClientException ||
      error is TimeoutException ||
      error is HandshakeException) {
    return const DriveException(DriveFailure.offline);
  }
  return const DriveException(DriveFailure.other);
}

const _quotaReasons = {
  'rateLimitExceeded',
  'userRateLimitExceeded',
  'dailyLimitExceeded',
  'storageQuotaExceeded',
  'quotaExceeded',
};

DriveFailure _failureOfStatus(drive.DetailedApiRequestError error) {
  final reasons = error.errors.map((e) => e.reason).whereType<String>();
  return switch (error.status) {
    401 => DriveFailure.notAuthorized,
    403 =>
      reasons.any(_quotaReasons.contains)
          ? DriveFailure.quota
          : DriveFailure.notAuthorized,
    404 => DriveFailure.notFound,
    429 => DriveFailure.quota,
    _ => DriveFailure.other,
  };
}

/// Client HTTP qui ajoute le jeton d'accès à chaque requête.
class _BearerClient extends http.BaseClient {
  _BearerClient(this._inner, this._token);

  final http.Client _inner;
  final String _token;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer $_token';
    return _inner.send(request);
  }
}

/// [DriveClient] sur l'API Drive v3, limité à `appDataFolder` (D1 et D3 de
/// l'étape 6.1). Les erreurs sont toutes traduites en `DriveException`.
class GoogleDriveClient implements DriveClient {
  GoogleDriveClient({required this._access, http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  final DriveAccessTokenSource _access;
  final http.Client _http;

  /// Exécute [operation] avec un jeton d'accès ; sur un refus 401, un seul
  /// nouvel essai avec un jeton rafraîchi (D4).
  Future<T> _run<T>(Future<T> Function(drive.DriveApi api) operation) async {
    try {
      var token = await _access.accessToken();
      try {
        return await operation(drive.DriveApi(_BearerClient(_http, token)));
      } on drive.DetailedApiRequestError catch (error) {
        if (error.status != 401) rethrow;
        token = await _access.refreshToken(token);
        return await operation(drive.DriveApi(_BearerClient(_http, token)));
      }
    } on Object catch (error) {
      throw driveExceptionFromError(error);
    }
  }

  static DriveFileInfo _info(drive.File file) => DriveFileInfo(
    id: file.id!,
    name: file.name ?? '',
    modifiedTime: (file.modifiedTime ?? DateTime.fromMillisecondsSinceEpoch(0))
        .toUtc(),
    revision:
        file.headRevisionId ??
        (file.modifiedTime?.toUtc().toIso8601String() ?? ''),
    size: int.tryParse(file.size ?? '') ?? 0,
  );

  static String _quote(String text) =>
      "'${text.replaceAll(r'\', r'\\').replaceAll("'", r"\'")}'";

  @override
  Future<DriveFileInfo?> findByName(String name) => _run((api) async {
    final list = await api.files.list(
      q: 'name = ${_quote(name)} and trashed = false',
      spaces: driveAppDataFolder,
      orderBy: 'modifiedTime desc',
      pageSize: 1,
      $fields: 'files($_fileFields)',
    );
    final files = list.files;
    return files == null || files.isEmpty ? null : _info(files.first);
  });

  @override
  Future<Uint8List> read(String fileId) => _run((api) async {
    final media = await api.files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;
    final builder = BytesBuilder(copy: false);
    await for (final chunk in media.stream) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  });

  @override
  Future<DriveFileInfo> create(
    String name,
    Uint8List bytes, {
    String mimeType = 'application/json',
  }) => _run((api) async {
    final file = await api.files.create(
      drive.File(name: name, parents: [driveAppDataFolder]),
      uploadMedia: drive.Media(
        Stream.value(bytes),
        bytes.length,
        contentType: mimeType,
      ),
      $fields: _fileFields,
    );
    return _info(file);
  });

  @override
  Future<DriveFileInfo> update(
    String fileId,
    Uint8List bytes, {
    String? expectedRevision,
  }) => _run((api) async {
    if (expectedRevision != null) {
      final current =
          await api.files.get(fileId, $fields: _fileFields) as drive.File;
      if (_info(current).revision != expectedRevision) {
        throw const DriveException(DriveFailure.modifiedElsewhere);
      }
    }
    final file = await api.files.update(
      drive.File(),
      fileId,
      uploadMedia: drive.Media(
        Stream.value(bytes),
        bytes.length,
        contentType: 'application/json',
      ),
      $fields: _fileFields,
    );
    return _info(file);
  });

  @override
  Future<void> delete(String fileId) => _run((api) => api.files.delete(fileId));
}
