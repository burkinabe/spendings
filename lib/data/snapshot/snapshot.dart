import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../database/app_database.dart';
import 'snapshot_exception.dart';
import 'snapshot_json.dart';

/// Version du **format** du snapshot (D2 de l'étape 6.2), indépendante de la
/// version du schéma de la base.
const snapshotFormatVersion = 1;

/// Nom du fichier de sauvegarde dans `appDataFolder` (D1 de l'étape 6.3).
const snapshotFileName = 'spendings-snapshot.json';

/// Photographie des données synchronisées (D1) : les cinq tables avec leurs
/// lignes supprimées (tombstones). `sms_imports` et `app_meta` n'en font pas
/// partie.
///
/// Contient des données personnelles : ne jamais le journaliser (D6).
@immutable
final class Snapshot {
  const Snapshot({
    required this.exportedAt,
    required this.deviceId,
    this.categories = const [],
    this.people = const [],
    this.transactions = const [],
    this.debts = const [],
    this.repayments = const [],
  });

  /// Instant de l'export (UTC).
  final DateTime exportedAt;

  /// Appareil qui a produit le snapshot.
  final String deviceId;

  final List<CategoryRow> categories;
  final List<PersonRow> people;
  final List<TransactionRow> transactions;
  final List<DebtRow> debts;
  final List<RepaymentRow> repayments;

  /// Octets UTF-8 du JSON, déterministes (D3) : lignes triées par `id`,
  /// clés dans un ordre fixe. Même contenu et même `exportedAt` donnent les
  /// mêmes octets.
  Uint8List toBytes() {
    List<Map<String, Object?>> table<T>(
      List<T> rows,
      String Function(T) id,
      Map<String, Object?> Function(T) toJson,
    ) {
      final sorted = [...rows]..sort((a, b) => id(a).compareTo(id(b)));
      return [for (final row in sorted) toJson(row)];
    }

    final document = <String, Object?>{
      'schemaVersion': snapshotFormatVersion,
      'exportedAt': utcText(exportedAt),
      'deviceId': deviceId,
      'data': <String, Object?>{
        'categories': table(categories, (r) => r.id, categoryToJson),
        'people': table(people, (r) => r.id, personToJson),
        'transactions': table(transactions, (r) => r.id, transactionToJson),
        'debts': table(debts, (r) => r.id, debtToJson),
        'repayments': table(repayments, (r) => r.id, repaymentToJson),
      },
    };
    return Uint8List.fromList(utf8.encode(jsonEncode(document)));
  }

  /// Lit un snapshot, sans rien écrire en base (D5). Lève
  /// [SnapshotException] : `unsupportedVersion` si `schemaVersion` est
  /// absent, inférieur à 1 ou plus récent que [snapshotFormatVersion] ;
  /// `invalid` pour tout autre défaut.
  factory Snapshot.fromBytes(Uint8List bytes) {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const SnapshotException(SnapshotFailure.invalid);
    }
    final root = JsonReader.of(decoded);

    if (!root.has('schemaVersion')) {
      throw const SnapshotException(SnapshotFailure.unsupportedVersion);
    }
    final version = root.integer('schemaVersion');
    if (version < 1 || version > snapshotFormatVersion) {
      throw const SnapshotException(SnapshotFailure.unsupportedVersion);
    }

    final data = root.object('data');
    List<T> rows<T>(String key, T Function(JsonReader) fromJson) => [
      for (final item in data.list(key)) fromJson(JsonReader.of(item)),
    ];

    return Snapshot(
      exportedAt: root.utc('exportedAt'),
      deviceId: root.string('deviceId'),
      categories: rows('categories', categoryFromJson),
      people: rows('people', personFromJson),
      transactions: rows('transactions', transactionFromJson),
      debts: rows('debts', debtFromJson),
      repayments: rows('repayments', repaymentFromJson),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Snapshot &&
      other.exportedAt == exportedAt &&
      other.deviceId == deviceId &&
      listEquals(other.categories, categories) &&
      listEquals(other.people, people) &&
      listEquals(other.transactions, transactions) &&
      listEquals(other.debts, debts) &&
      listEquals(other.repayments, repayments);

  @override
  int get hashCode => Object.hash(
    exportedAt,
    deviceId,
    Object.hashAll(categories),
    Object.hashAll(people),
    Object.hashAll(transactions),
    Object.hashAll(debts),
    Object.hashAll(repayments),
  );

  /// Ne révèle aucune donnée : seulement les effectifs.
  @override
  String toString() =>
      'Snapshot(categories: ${categories.length}, people: ${people.length}, '
      'transactions: ${transactions.length}, debts: ${debts.length}, '
      'repayments: ${repayments.length})';
}
