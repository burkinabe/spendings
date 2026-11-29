import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/people/domain/person.dart';

void main() {
  late AppDatabase db;
  late PersonRepository repository;
  late DateTime now;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime.utc(2026, 11, 29, 10);
    repository = PersonRepository(db, () => now);
  });

  tearDown(() => db.close());

  Future<PersonRow> rowOf(String id) =>
      (db.select(db.people)..where((t) => t.id.equals(id))).getSingle();

  group('règles', () {
    test('clé de nom : sans casse, accents ni espaces', () {
      expect(personNameKey('  Éloïse '), 'eloise');
      expect(personNameKey('ALI'), personNameKey('ali'));
    });

    test('téléphone : vide, valide, invalide', () {
      expect(parsePhone('  '), (phone: null, valid: true));
      expect(parsePhone(' +226 70 12 34 56 '), (
        phone: '+226 70 12 34 56',
        valid: true,
      ));
      expect(parsePhone('70-12-34-56'), (phone: '70-12-34-56', valid: true));
      expect(parsePhone('(01) 23.45.67'), (
        phone: '(01) 23.45.67',
        valid: true,
      ));
      expect(parsePhone('abc').valid, isFalse);
      expect(parsePhone('12 34').valid, isFalse);
      expect(parsePhone('1' * 31).valid, isFalse);
    });
  });

  test('ajouter : nom nettoyé, téléphone, champs de synchro', () async {
    final ali = await repository.add(name: '  Ali ', phone: '70 12 34 56');

    final row = await rowOf(ali.id);
    expect(row.name, 'Ali');
    expect(row.phone, '70 12 34 56');
    expect(row.updatedAt, now);
    expect(row.deletedAt, isNull);
    expect(row.deviceId, isNotEmpty);
  });

  test('liste triée par nom, sans casse ni accents', () async {
    for (final name in ['awa', 'Zoé', 'Éloïse', 'ali', 'Bintou']) {
      await repository.add(name: name);
    }

    final names = (await repository.watchAll().first).map((p) => p.name);
    expect(names, ['ali', 'awa', 'Bintou', 'Éloïse', 'Zoé']);
  });

  test('modifier, supprimer, restaurer ; updatedAt croissant', () async {
    final ali = await repository.add(name: 'Ali');

    expect(
      await repository.update(id: ali.id, name: 'Ali K.', phone: '700000'),
      isTrue,
    );
    var row = await rowOf(ali.id);
    expect(row.name, 'Ali K.');
    expect(row.phone, '700000');
    expect(row.updatedAt, now.add(const Duration(milliseconds: 1)));

    expect(await repository.delete(ali.id), isTrue);
    expect(await repository.delete(ali.id), isFalse);
    expect(await repository.watchAll().first, isEmpty);
    expect(await repository.findById(ali.id), isNull);
    expect(
      await repository.update(id: ali.id, name: 'X'),
      isFalse,
      reason: 'une personne supprimée ne se modifie pas',
    );

    now = now.add(const Duration(minutes: 1));
    expect(await repository.restore(ali.id), isTrue);
    expect(await repository.restore(ali.id), isFalse);
    row = await rowOf(ali.id);
    expect(row.deletedAt, isNull);
    expect(row.updatedAt, now);
    expect((await repository.findById(ali.id))!.name, 'Ali K.');
  });

  test(
    'homonymes : sans casse ni accents ; soi-même et supprimés exclus',
    () async {
      final ali = await repository.add(name: 'Ali');
      final eloise = await repository.add(name: 'Éloïse');

      expect(await repository.hasHomonym(' ALI '), isTrue);
      expect(await repository.hasHomonym('eloise'), isTrue);
      expect(await repository.hasHomonym('Awa'), isFalse);
      expect(await repository.hasHomonym('Ali', exceptId: ali.id), isFalse);

      await repository.delete(eloise.id);
      expect(await repository.hasHomonym('Éloïse'), isFalse);
    },
  );
}
