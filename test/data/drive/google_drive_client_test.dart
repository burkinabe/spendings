import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spendings/data/drive/drive_access.dart';
import 'package:spendings/data/drive/drive_exception.dart';
import 'package:spendings/data/drive/google_drive_client.dart';

class _Access implements DriveAccessTokenSource {
  _Access({this.error});

  final tokens = const ['tok-1', 'tok-2'];
  final DriveException? error;
  int accessCalls = 0;
  int refreshCalls = 0;

  @override
  Future<String> accessToken() async {
    accessCalls++;
    if (error != null) throw error!;
    return tokens.first;
  }

  @override
  Future<String> refreshToken(String rejectedToken) async {
    refreshCalls++;
    return tokens[1];
  }

  @override
  Future<bool> requestAccess() async => true;
}

Uint8List _bytes(String text) => Uint8List.fromList(utf8.encode(text));

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

http.Response _error(int status, [String reason = 'x']) => _json({
  'error': {
    'code': status,
    'message': 'ignoré',
    'errors': [
      {'reason': reason, 'message': 'ignoré'},
    ],
  },
}, status);

Map<String, Object> _file({
  String id = 'f1',
  String name = 'a.json',
  String revision = 'rev-3',
  String size = '7',
}) => {
  'id': id,
  'name': name,
  'modifiedTime': '2026-12-03T10:00:00.000Z',
  'headRevisionId': revision,
  'size': size,
};

/// Contenu envoyé dans un envoi multipart : la partie fichier est en base64.
String _uploadedContent(http.Request request) {
  final match = RegExp(r'Content-Transfer-Encoding: base64\r\n\r\n([^\r]+)')
      .firstMatch(request.body)!;
  return utf8.decode(base64Decode(match.group(1)!));
}

Matcher _failure(DriveFailure failure) =>
    throwsA(isA<DriveException>().having((e) => e.failure, 'failure', failure));

void main() {
  late List<http.BaseRequest> requests;

  GoogleDriveClient clientWith(
    Future<http.Response> Function(http.Request request) handler, {
    _Access? access,
  }) {
    requests = [];
    return GoogleDriveClient(
      access: access ?? _Access(),
      httpClient: MockClient((request) {
        requests.add(request);
        return handler(request);
      }),
    );
  }

  group('findByName', () {
    test('renvoie le fichier trouvé, dans appDataFolder seulement', () async {
      final client = clientWith(
        (_) async => _json({
          'files': [_file()],
        }),
      );

      final info = await client.findByName('a.json');

      expect(info!.id, 'f1');
      expect(info.name, 'a.json');
      expect(info.revision, 'rev-3');
      expect(info.size, 7);
      expect(info.modifiedTime, DateTime.utc(2026, 12, 3, 10));
      final request = requests.single;
      expect(request.method, 'GET');
      expect(request.url.path, '/drive/v3/files');
      expect(request.url.queryParameters['spaces'], 'appDataFolder');
      expect(
        request.url.queryParameters['q'],
        "name = 'a.json' and trashed = false",
      );
      expect(
        request.url.queryParameters['fields'],
        'files(id,name,modifiedTime,headRevisionId,size)',
      );
      expect(request.headers['Authorization'], 'Bearer tok-1');
    });

    test('aucun fichier : null', () async {
      final client = clientWith((_) async => _json({'files': <Object>[]}));
      expect(await client.findByName('a.json'), isNull);
    });

    test(
      'le nom est échappé dans la requête (apostrophe, antislash)',
      () async {
        final client = clientWith((_) async => _json({'files': <Object>[]}));
        await client.findByName(r"l'a\b");

        expect(
          requests.single.url.queryParameters['q'],
          r"name = 'l\'a\\b' and trashed = false",
        );
      },
    );
  });

  group('read', () {
    test('télécharge le contenu', () async {
      final client = clientWith(
        (_) async => http.Response.bytes(
          _bytes('{"a":1}'),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );

      expect(utf8.decode(await client.read('f1')), '{"a":1}');
      final request = requests.single;
      expect(request.method, 'GET');
      expect(request.url.path, '/drive/v3/files/f1');
      expect(request.url.queryParameters['alt'], 'media');
    });
  });

  group('create', () {
    test('crée dans appDataFolder avec le contenu', () async {
      final client = clientWith((_) async => _json(_file(name: 'b.json')));

      final info = await client.create('b.json', _bytes('{"b":2}'));

      expect(info.name, 'b.json');
      final request = requests.single as http.Request;
      expect(request.method, 'POST');
      expect(request.url.path, '/upload/drive/v3/files');
      expect(request.url.queryParameters['uploadType'], 'multipart');
      expect(request.body, contains('"parents":["appDataFolder"]'));
      expect(request.body, contains('"name":"b.json"'));
      expect(_uploadedContent(request), '{"b":2}');
      expect(request.headers['Authorization'], 'Bearer tok-1');
    });
  });

  group('update', () {
    test('sans expectedRevision : une seule requête PATCH', () async {
      final client = clientWith((_) async => _json(_file(revision: 'rev-4')));

      final info = await client.update('f1', _bytes('nouveau'));

      expect(info.revision, 'rev-4');
      final request = requests.single as http.Request;
      expect(request.method, 'PATCH');
      expect(request.url.path, '/upload/drive/v3/files/f1');
      expect(_uploadedContent(request), 'nouveau');
    });

    test('expectedRevision correcte : lit la révision puis écrit', () async {
      final client = clientWith(
        (request) async => request.method == 'GET'
            ? _json(_file(revision: 'rev-3'))
            : _json(_file(revision: 'rev-4')),
      );

      final info = await client.update(
        'f1',
        _bytes('nouveau'),
        expectedRevision: 'rev-3',
      );

      expect(info.revision, 'rev-4');
      expect(requests.map((r) => r.method), ['GET', 'PATCH']);
    });

    test('expectedRevision périmée : modifié ailleurs, rien écrit', () async {
      final client = clientWith((_) async => _json(_file(revision: 'rev-5')));

      await expectLater(
        client.update('f1', _bytes('nouveau'), expectedRevision: 'rev-3'),
        _failure(DriveFailure.modifiedElsewhere),
      );
      expect(requests.map((r) => r.method), ['GET']);
    });
  });

  group('delete', () {
    test('supprime le fichier', () async {
      final client = clientWith((_) async => http.Response('', 204));

      await client.delete('f1');

      final request = requests.single;
      expect(request.method, 'DELETE');
      expect(request.url.path, '/drive/v3/files/f1');
    });
  });

  group('autorisation', () {
    test('sans autorisation : non autorisé, aucune requête', () async {
      final client = clientWith(
        (_) async => _json({'files': <Object>[]}),
        access: _Access(
          error: const DriveException(DriveFailure.notAuthorized),
        ),
      );

      await expectLater(
        client.findByName('a.json'),
        _failure(DriveFailure.notAuthorized),
      );
      expect(requests, isEmpty);
    });

    test(
      '401 puis succès : un seul nouvel essai avec un jeton frais',
      () async {
        var first = true;
        final access = _Access();
        final client = clientWith((request) async {
          if (first) {
            first = false;
            return _error(401, 'authError');
          }
          return _json({
            'files': [_file()],
          });
        }, access: access);

        final info = await client.findByName('a.json');

        expect(info, isNotNull);
        expect(access.refreshCalls, 1);
        expect(requests.map((r) => r.headers['Authorization']), [
          'Bearer tok-1',
          'Bearer tok-2',
        ]);
      },
    );

    test('401 deux fois : non autorisé, sans boucle', () async {
      final access = _Access();
      final client = clientWith(
        (_) async => _error(401, 'authError'),
        access: access,
      );

      await expectLater(
        client.findByName('a.json'),
        _failure(DriveFailure.notAuthorized),
      );
      expect(requests, hasLength(2));
      expect(access.refreshCalls, 1);
    });
  });

  group('erreurs', () {
    Future<void> expectFailure(
      Future<http.Response> Function(http.Request) handler,
      DriveFailure failure,
    ) async {
      final client = clientWith(handler);
      await expectLater(client.findByName('a.json'), _failure(failure));
    }

    test('403 quota', () async {
      await expectFailure(
        (_) async => _error(403, 'storageQuotaExceeded'),
        DriveFailure.quota,
      );
      await expectFailure(
        (_) async => _error(403, 'userRateLimitExceeded'),
        DriveFailure.quota,
      );
    });

    test('403 autre : non autorisé', () async {
      await expectFailure(
        (_) async => _error(403, 'insufficientPermissions'),
        DriveFailure.notAuthorized,
      );
    });

    test('404 : introuvable', () async {
      await expectFailure(
        (_) async => _error(404, 'notFound'),
        DriveFailure.notFound,
      );
    });

    test('429 : quota', () async {
      await expectFailure(
        (_) async => _error(429, 'rateLimitExceeded'),
        DriveFailure.quota,
      );
    });

    test('5xx : autre', () async {
      await expectFailure(
        (_) async => _error(503, 'backendError'),
        DriveFailure.other,
      );
    });

    test('réseau : hors-ligne', () async {
      await expectFailure(
        (_) async => throw const SocketException('Failed host lookup'),
        DriveFailure.offline,
      );
      await expectFailure(
        (_) async => throw http.ClientException('connexion perdue'),
        DriveFailure.offline,
      );
      await expectFailure(
        (_) async => throw TimeoutException('trop long'),
        DriveFailure.offline,
      );
    });

    test('erreur inattendue : autre, sans texte brut', () async {
      final client = clientWith((_) async => throw StateError('secret'));
      Object? caught;
      try {
        await client.findByName('a.json');
      } on Object catch (error) {
        caught = error;
      }

      expect(caught, isA<DriveException>());
      expect(caught.toString(), isNot(contains('secret')));
      expect((caught! as DriveException).failure, DriveFailure.other);
    });
  });
}
