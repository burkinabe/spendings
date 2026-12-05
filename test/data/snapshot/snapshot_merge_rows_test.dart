import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/data/snapshot/snapshot_merge.dart';

/// Ligne minimale : seuls `id`, `updatedAt` et `deviceId` comptent pour la
/// règle ; `value` permet de savoir quelle version a été gardée.
typedef _Row = ({
  String id,
  DateTime updatedAt,
  String deviceId,
  DateTime? deletedAt,
  String value,
});

DateTime _at(int minute) => DateTime.utc(2026, 12, 4, 10, minute);

_Row _row(
  String id, {
  required int at,
  String device = 'a',
  bool deleted = false,
  String value = 'v',
}) => (
  id: id,
  updatedAt: _at(at),
  deviceId: device,
  deletedAt: deleted ? _at(at) : null,
  value: value,
);

List<_Row> _merge(List<_Row> local, List<_Row> remote) => mergeRows<_Row>(
  local,
  remote,
  id: (r) => r.id,
  updatedAt: (r) => r.updatedAt,
  deviceId: (r) => r.deviceId,
);

void main() {
  group('mergeRows', () {
    test('deux côtés vides : résultat vide', () {
      expect(_merge([], []), isEmpty);
    });

    test('ligne présente seulement en local : reprise telle quelle', () {
      final row = _row('1', at: 1, value: 'local');
      expect(_merge([row], []), [row]);
    });

    test('ligne présente seulement en distant : reprise telle quelle', () {
      final row = _row('1', at: 1, value: 'distant');
      expect(_merge([], [row]), [row]);
    });

    test('lignes différentes des deux côtés : union, triée par id', () {
      final merged = _merge(
        [_row('c', at: 1), _row('a', at: 1)],
        [_row('d', at: 1), _row('b', at: 1)],
      );
      expect(merged.map((r) => r.id), ['a', 'b', 'c', 'd']);
    });

    test('ligne identique des deux côtés : une seule ligne', () {
      final row = _row('1', at: 1);
      expect(_merge([row], [row]), [row]);
    });

    test('la version locale plus récente gagne', () {
      final local = _row('1', at: 5, value: 'local');
      final remote = _row('1', at: 2, value: 'distant', device: 'z');
      expect(_merge([local], [remote]), [local]);
    });

    test('la version distante plus récente gagne', () {
      final local = _row('1', at: 2, value: 'local', device: 'z');
      final remote = _row('1', at: 5, value: 'distant');
      expect(_merge([local], [remote]), [remote]);
    });

    test('la ligne gagnante est prise en entier, sans mélange de champs', () {
      final local = _row('1', at: 2, value: 'local');
      final remote = _row('1', at: 5, value: 'distant', device: 'b');
      final result = _merge([local], [remote]).single;
      expect(result, remote);
      expect(result.value, 'distant');
      expect(result.deviceId, 'b');
    });

    group('égalité d\'updatedAt', () {
      test('le deviceId le plus grand gagne (distant)', () {
        final local = _row('1', at: 3, device: 'a', value: 'local');
        final remote = _row('1', at: 3, device: 'b', value: 'distant');
        expect(_merge([local], [remote]), [remote]);
      });

      test('le deviceId le plus grand gagne (local)', () {
        final local = _row('1', at: 3, device: 'b', value: 'local');
        final remote = _row('1', at: 3, device: 'a', value: 'distant');
        expect(_merge([local], [remote]), [local]);
      });

      test('égalité totale : la version locale est gardée', () {
        final local = _row('1', at: 3, value: 'local');
        final remote = _row('1', at: 3, value: 'distant');
        expect(_merge([local], [remote]), [local]);
      });

      test('même résultat en inversant les rôles', () {
        final a = _row('1', at: 3, device: 'a', value: 'a');
        final b = _row('1', at: 3, device: 'b', value: 'b');
        expect(_merge([a], [b]), _merge([b], [a]));
      });
    });

    group('suppressions', () {
      test('un tombstone plus récent gagne sur une modification', () {
        final edited = _row('1', at: 2, value: 'modifiée');
        final deleted = _row('1', at: 5, deleted: true, device: 'b');
        expect(_merge([edited], [deleted]), [deleted]);
        expect(_merge([deleted], [edited]), [deleted]);
      });

      test('une modification plus récente gagne sur un tombstone', () {
        final deleted = _row('1', at: 2, deleted: true);
        final edited = _row('1', at: 5, value: 'modifiée', device: 'b');
        final result = _merge([deleted], [edited]);
        expect(result, [edited]);
        expect(result.single.deletedAt, isNull);
        expect(_merge([edited], [deleted]), [edited]);
      });

      test('un tombstone présent d\'un seul côté est conservé', () {
        final deleted = _row('1', at: 2, deleted: true);
        expect(_merge([deleted], []), [deleted]);
        expect(_merge([], [deleted]), [deleted]);
      });

      test('deux tombstones : le plus récent gagne', () {
        final old = _row('1', at: 2, deleted: true, device: 'z');
        final recent = _row('1', at: 4, deleted: true);
        expect(_merge([old], [recent]), [recent]);
      });
    });

    test('lignes mélangées : chaque id est résolu séparément', () {
      final merged = _merge(
        [
          _row('1', at: 5, value: 'local'),
          _row('2', at: 1, value: 'local'),
          _row('3', at: 2, value: 'local'),
        ],
        [
          _row('1', at: 2, value: 'distant'),
          _row('2', at: 4, value: 'distant'),
          _row('4', at: 1, value: 'distant'),
        ],
      );
      expect(merged.map((r) => (r.id, r.value)), [
        ('1', 'local'),
        ('2', 'distant'),
        ('3', 'local'),
        ('4', 'distant'),
      ]);
    });

    test('les listes passées ne sont pas modifiées', () {
      final local = [_row('b', at: 1), _row('a', at: 1)];
      final remote = [_row('c', at: 1), _row('a', at: 9, value: 'x')];
      final localBefore = [...local];
      final remoteBefore = [...remote];

      _merge(local, remote);

      expect(local, localBefore);
      expect(remote, remoteBefore);
    });

    test('l\'ordre des entrées est sans effet sur le résultat', () {
      final rows = [
        _row('a', at: 1),
        _row('b', at: 2),
        _row('c', at: 3, deleted: true),
      ];
      expect(
        _merge(rows, rows.reversed.toList()),
        _merge(rows.reversed.toList(), rows),
      );
    });
  });
}
