import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/snapshot/snapshot.dart';
import 'package:spendings/data/snapshot/snapshot_fingerprint.dart';

DateTime _at(int minute) => DateTime.utc(2026, 12, 7, 10, minute);

PersonRow _person(String id, {String name = 'Ali', int at = 0}) =>
    PersonRow(id: id, name: name, updatedAt: _at(at), deviceId: 'a');

Snapshot _snap({
  List<PersonRow> people = const [],
  DateTime? exportedAt,
  String deviceId = 'a',
}) => Snapshot(
  exportedAt: exportedAt ?? _at(0),
  deviceId: deviceId,
  people: people,
);

void main() {
  group('snapshotFingerprint', () {
    test('stable : même contenu, même empreinte', () {
      final people = [_person('1'), _person('2')];
      expect(
        snapshotFingerprint(_snap(people: people)),
        snapshotFingerprint(_snap(people: people)),
      );
    });

    test("insensible à la date d'export et à l'appareil", () {
      final people = [_person('1')];
      expect(
        snapshotFingerprint(_snap(people: people)),
        snapshotFingerprint(
          _snap(people: people, exportedAt: _at(40), deviceId: 'z'),
        ),
      );
    });

    test("insensible à l'ordre des lignes", () {
      expect(
        snapshotFingerprint(_snap(people: [_person('1'), _person('2')])),
        snapshotFingerprint(_snap(people: [_person('2'), _person('1')])),
      );
    });

    test('sensible à une ligne ajoutée, modifiée ou supprimée', () {
      final base = snapshotFingerprint(_snap(people: [_person('1')]));
      expect(
        snapshotFingerprint(_snap(people: [_person('1'), _person('2')])),
        isNot(base),
      );
      expect(
        snapshotFingerprint(_snap(people: [_person('1', name: 'Bob')])),
        isNot(base),
      );
      expect(
        snapshotFingerprint(_snap(people: [_person('1', at: 5)])),
        isNot(base),
      );
      expect(snapshotFingerprint(_snap()), isNot(base));
    });

    test('forme : 16 caractères hexadécimaux, pas de contenu', () {
      final fingerprint = snapshotFingerprint(
        _snap(people: [_person('1', name: 'Secret')]),
      );
      expect(fingerprint, matches(RegExp(r'^[0-9a-f]{16}$')));
    });
  });
}
