import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/data/database/tables/sync_columns.dart';

part 'sync_columns_test.g.dart';

/// Table factice pour vérifier le mixin, en attendant les vraies tables.
class Notes extends Table with SyncColumns {
  TextColumn get body => text()();
}

@DriftDatabase(tables: [Notes])
class _TestDatabase extends _$_TestDatabase {
  _TestDatabase() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 1;
}

void main() {
  late _TestDatabase db;

  setUp(() => db = _TestDatabase());
  tearDown(() => db.close());

  const id = '3f2b8c1e-6a4d-4e0f-9b7a-1c2d3e4f5a6b';
  final updatedAt = DateTime.utc(2026, 11, 28, 10, 30);

  NotesCompanion note({String noteId = id, String body = 'x'}) =>
      NotesCompanion.insert(
        id: noteId,
        updatedAt: updatedAt,
        deviceId: 'device-a',
        body: body,
      );

  test('ajoute id, updatedAt, deletedAt et deviceId', () async {
    await db.into(db.notes).insert(note());

    final row = await db.select(db.notes).getSingle();
    expect(row.id, id);
    expect(row.updatedAt, updatedAt);
    expect(row.updatedAt.isUtc, isTrue);
    expect(row.deletedAt, isNull);
    expect(row.deviceId, 'device-a');
  });

  test('id est la clé primaire', () async {
    await db.into(db.notes).insert(note());

    expect(
      () => db.into(db.notes).insert(note(body: 'doublon')),
      throwsA(isA<SqliteException>()),
    );
  });

  test('id doit être un UUID de 36 caractères', () async {
    expect(
      () => db.into(db.notes).insert(note(noteId: 'court')),
      throwsA(isA<InvalidDataException>()),
    );
  });

  test('les dates sont stockées en texte ISO-8601', () async {
    await db.into(db.notes).insert(note());

    final raw = await db
        .customSelect('SELECT updated_at FROM notes')
        .getSingle();
    expect(raw.read<String>('updated_at'), startsWith('2026-11-28T10:30:00'));
  });
}
