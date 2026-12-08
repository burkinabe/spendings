import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/clock.dart';
import '../../../data/database/app_database.dart';
import '../../../data/database/database_providers.dart';
import '../domain/person.dart';

/// Accès aux personnes stockées dans la base locale.
class PersonRepository {
  PersonRepository(this._db, this._now);

  final AppDatabase _db;
  final DateTime Function() _now;

  /// Personnes non supprimées, triées par nom sans casse ni accents (D3).
  Stream<List<Person>> watchAll() {
    final query = _db.select(_db.people)..where((t) => t.deletedAt.isNull());
    return query.watch().map((rows) {
      final people = rows.map(toDomain).toList();
      people.sort((a, b) {
        final byName = personNameKey(a.name).compareTo(personNameKey(b.name));
        return byName != 0 ? byName : a.id.compareTo(b.id);
      });
      return people;
    });
  }

  /// Comme [watchAll], en lecture simple (la recherche, étape 7.1).
  Future<List<Person>> listAll() async {
    final rows = await (_db.select(
      _db.people,
    )..where((t) => t.deletedAt.isNull())).get();
    final people = rows.map(toDomain).toList();
    people.sort((a, b) {
      final byName = personNameKey(a.name).compareTo(personNameKey(b.name));
      return byName != 0 ? byName : a.id.compareTo(b.id);
    });
    return people;
  }

  /// La personne non supprimée [id], ou `null`.
  Future<Person?> findById(String id) async {
    final row = await (_db.select(
      _db.people,
    )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).getSingleOrNull();
    return row == null ? null : toDomain(row);
  }

  /// La personne non supprimée [id] en direct, ou `null` (détail, D9 de la
  /// phase 2.7).
  Stream<Person?> watchById(String id) =>
      (_db.select(_db.people)
            ..where((t) => t.id.equals(id) & t.deletedAt.isNull()))
          .watchSingleOrNull()
          .map((row) => row == null ? null : toDomain(row));

  /// Ajoute une personne et la renvoie.
  Future<Person> add({required String name, String? phone}) async {
    final person = Person(
      id: const Uuid().v4(),
      name: normalizePersonName(name),
      phone: phone,
    );
    await _db
        .into(_db.people)
        .insert(
          PeopleCompanion.insert(
            id: person.id,
            updatedAt: _now().toUtc(),
            deviceId: await _db.deviceId(),
            name: person.name,
            phone: Value(person.phone),
          ),
        );
    return person;
  }

  /// Modifie la personne active [id] ; `false` si elle n'existe plus.
  Future<bool> update({
    required String id,
    required String name,
    String? phone,
  }) => _change(
    id,
    deleted: false,
    (updatedAt, deviceId) => PeopleCompanion(
      updatedAt: Value(updatedAt),
      deviceId: Value(deviceId),
      name: Value(normalizePersonName(name)),
      phone: Value(phone),
    ),
  );

  /// Supprime logiquement la personne active [id] (D8).
  Future<bool> delete(String id) => _change(
    id,
    deleted: false,
    (updatedAt, deviceId) => PeopleCompanion(
      updatedAt: Value(updatedAt),
      deviceId: Value(deviceId),
      deletedAt: Value(updatedAt),
    ),
  );

  /// Annule la suppression de [id] ; `false` si elle n'est pas supprimée.
  Future<bool> restore(String id) => _change(
    id,
    deleted: true,
    (updatedAt, deviceId) => PeopleCompanion(
      updatedAt: Value(updatedAt),
      deviceId: Value(deviceId),
      deletedAt: const Value(null),
    ),
  );

  /// Vrai si une autre personne non supprimée porte déjà ce nom, sans casse
  /// ni accents ni espaces aux extrémités (D6).
  Future<bool> hasHomonym(String name, {String? exceptId}) async {
    final rows = await (_db.select(
      _db.people,
    )..where((t) => t.deletedAt.isNull())).get();
    return hasHomonymIn(rows.map(toDomain), name, exceptId: exceptId);
  }

  /// Applique [changes] à la ligne [id] si elle est supprimée ([deleted]) ou
  /// active, avec un `updatedAt` strictement plus récent (D10).
  Future<bool> _change(
    String id,
    PeopleCompanion Function(DateTime updatedAt, String deviceId) changes, {
    required bool deleted,
  }) {
    return _db.transaction(() async {
      final p = _db.people;
      final row =
          await (_db.select(p)..where(
                (r) =>
                    r.id.equals(id) &
                    (deleted ? r.deletedAt.isNotNull() : r.deletedAt.isNull()),
              ))
              .getSingleOrNull();
      if (row == null) return false;
      final now = _now().toUtc();
      final updatedAt = now.isAfter(row.updatedAt)
          ? now
          : row.updatedAt.add(const Duration(milliseconds: 1));
      await (_db.update(p)..where((r) => r.id.equals(id))).write(
        changes(updatedAt, await _db.deviceId()),
      );
      return true;
    });
  }

  static Person toDomain(PersonRow row) =>
      Person(id: row.id, name: row.name, phone: row.phone);
}

final personRepositoryProvider = Provider<PersonRepository>(
  (ref) => PersonRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(clockProvider),
  ),
);

/// Personnes non supprimées, triées par nom, en direct.
final peopleProvider = StreamProvider<List<Person>>(
  (ref) => ref.watch(personRepositoryProvider).watchAll(),
);

/// Une personne en direct, pour son détail (`null` si absente ou
/// supprimée).
final personByIdProvider = StreamProvider.family<Person?, String>(
  (ref, id) => ref.watch(personRepositoryProvider).watchById(id),
);
