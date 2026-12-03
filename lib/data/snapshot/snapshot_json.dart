import '../../core/local_date.dart';
import '../../features/categories/domain/category.dart';
import '../../features/debts/domain/debt.dart';
import '../../features/transactions/domain/transaction.dart';
import '../database/app_database.dart';
import 'snapshot_exception.dart';

/// Lecture stricte d'un objet JSON : tout champ absent ou de mauvais type
/// lève `SnapshotException(invalid)`, sans reprendre la valeur fautive (D5).
final class JsonReader {
  JsonReader(this._map);

  /// Lit [value] comme un objet JSON.
  factory JsonReader.of(Object? value) {
    if (value is Map<String, Object?>) return JsonReader(value);
    throw const SnapshotException(SnapshotFailure.invalid);
  }

  final Map<String, Object?> _map;

  bool has(String key) => _map.containsKey(key);

  Never _fail() => throw const SnapshotException(SnapshotFailure.invalid);

  String string(String key) {
    final value = _map[key];
    return value is String ? value : _fail();
  }

  String? stringOrNull(String key) {
    final value = _map[key];
    if (value == null) return null;
    return value is String ? value : _fail();
  }

  int integer(String key) {
    final value = _map[key];
    return value is int ? value : _fail();
  }

  /// Instant UTC ISO-8601 avec `Z`.
  DateTime utc(String key) => _parseUtc(string(key));

  DateTime? utcOrNull(String key) {
    final text = stringOrNull(key);
    return text == null ? null : _parseUtc(text);
  }

  LocalDate day(String key) => _parseDay(string(key));

  LocalDate? dayOrNull(String key) {
    final text = stringOrNull(key);
    return text == null ? null : _parseDay(text);
  }

  T enumValue<T extends Enum>(String key, List<T> values) {
    final name = string(key);
    for (final value in values) {
      if (value.name == name) return value;
    }
    return _fail();
  }

  List<Object?> list(String key) {
    final value = _map[key];
    return value is List<Object?> ? value : _fail();
  }

  JsonReader object(String key) => JsonReader.of(_map[key]);

  DateTime _parseUtc(String text) {
    final parsed = DateTime.tryParse(text);
    if (parsed == null || !parsed.isUtc) _fail();
    return parsed;
  }

  LocalDate _parseDay(String text) {
    try {
      return LocalDate.parse(text);
    } on FormatException {
      _fail();
    }
  }
}

String utcText(DateTime value) => value.toUtc().toIso8601String();

String? utcTextOrNull(DateTime? value) => value == null ? null : utcText(value);

// Les clés sont écrites dans un ordre fixe : le JSON est déterministe (D3).

Map<String, Object?> categoryToJson(CategoryRow row) => {
  'id': row.id,
  'updatedAt': utcText(row.updatedAt),
  'deletedAt': utcTextOrNull(row.deletedAt),
  'deviceId': row.deviceId,
  'key': row.key,
  'name': row.name,
  'type': row.type.name,
  'icon': row.icon,
  'color': row.color,
  'sortOrder': row.sortOrder,
  'archivedAt': utcTextOrNull(row.archivedAt),
};

CategoryRow categoryFromJson(JsonReader json) => CategoryRow(
  id: json.string('id'),
  updatedAt: json.utc('updatedAt'),
  deletedAt: json.utcOrNull('deletedAt'),
  deviceId: json.string('deviceId'),
  key: json.stringOrNull('key'),
  name: json.stringOrNull('name'),
  type: json.enumValue('type', CategoryType.values),
  icon: json.string('icon'),
  color: json.integer('color'),
  sortOrder: json.integer('sortOrder'),
  archivedAt: json.utcOrNull('archivedAt'),
);

Map<String, Object?> personToJson(PersonRow row) => {
  'id': row.id,
  'updatedAt': utcText(row.updatedAt),
  'deletedAt': utcTextOrNull(row.deletedAt),
  'deviceId': row.deviceId,
  'name': row.name,
  'phone': row.phone,
};

PersonRow personFromJson(JsonReader json) => PersonRow(
  id: json.string('id'),
  updatedAt: json.utc('updatedAt'),
  deletedAt: json.utcOrNull('deletedAt'),
  deviceId: json.string('deviceId'),
  name: json.string('name'),
  phone: json.stringOrNull('phone'),
);

Map<String, Object?> transactionToJson(TransactionRow row) => {
  'id': row.id,
  'updatedAt': utcText(row.updatedAt),
  'deletedAt': utcTextOrNull(row.deletedAt),
  'deviceId': row.deviceId,
  'type': row.type.name,
  'amountMinor': row.amountMinor,
  'currency': row.currency,
  'date': row.date.toIso(),
  'categoryId': row.categoryId,
  'note': row.note,
  'source': row.source.name,
  'externalRef': row.externalRef,
};

TransactionRow transactionFromJson(JsonReader json) => TransactionRow(
  id: json.string('id'),
  updatedAt: json.utc('updatedAt'),
  deletedAt: json.utcOrNull('deletedAt'),
  deviceId: json.string('deviceId'),
  type: json.enumValue('type', TransactionType.values),
  amountMinor: json.integer('amountMinor'),
  currency: json.string('currency'),
  date: json.day('date'),
  categoryId: json.string('categoryId'),
  note: json.stringOrNull('note'),
  source: json.enumValue('source', TransactionSource.values),
  externalRef: json.stringOrNull('externalRef'),
);

Map<String, Object?> debtToJson(DebtRow row) => {
  'id': row.id,
  'updatedAt': utcText(row.updatedAt),
  'deletedAt': utcTextOrNull(row.deletedAt),
  'deviceId': row.deviceId,
  'direction': row.direction.sqlName,
  'personId': row.personId,
  'amountMinor': row.amountMinor,
  'currency': row.currency,
  'date': row.date.toIso(),
  'dueDate': row.dueDate?.toIso(),
  'note': row.note,
};

DebtRow debtFromJson(JsonReader json) {
  final directionName = json.string('direction');
  final direction = DebtDirection.values
      .where((d) => d.sqlName == directionName)
      .firstOrNull;
  if (direction == null) {
    throw const SnapshotException(SnapshotFailure.invalid);
  }
  return DebtRow(
    id: json.string('id'),
    updatedAt: json.utc('updatedAt'),
    deletedAt: json.utcOrNull('deletedAt'),
    deviceId: json.string('deviceId'),
    direction: direction,
    personId: json.string('personId'),
    amountMinor: json.integer('amountMinor'),
    currency: json.string('currency'),
    date: json.day('date'),
    dueDate: json.dayOrNull('dueDate'),
    note: json.stringOrNull('note'),
  );
}

Map<String, Object?> repaymentToJson(RepaymentRow row) => {
  'id': row.id,
  'updatedAt': utcText(row.updatedAt),
  'deletedAt': utcTextOrNull(row.deletedAt),
  'deviceId': row.deviceId,
  'debtId': row.debtId,
  'amountMinor': row.amountMinor,
  'currency': row.currency,
  'date': row.date.toIso(),
  'note': row.note,
};

RepaymentRow repaymentFromJson(JsonReader json) => RepaymentRow(
  id: json.string('id'),
  updatedAt: json.utc('updatedAt'),
  deletedAt: json.utcOrNull('deletedAt'),
  deviceId: json.string('deviceId'),
  debtId: json.string('debtId'),
  amountMinor: json.integer('amountMinor'),
  currency: json.string('currency'),
  date: json.day('date'),
  note: json.stringOrNull('note'),
);
