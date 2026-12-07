import 'snapshot.dart';

/// Empreinte du **contenu** d'un [Snapshot] (étape 6.7, D5).
///
/// Déterministe : calculée sur le snapshot canonique (lignes triées par `id`)
/// sans la date d'export ni l'appareil, donc deux exports du même contenu
/// donnent la même empreinte, et tout changement d'une ligne d'une des cinq
/// tables la change. Sert uniquement à savoir si les données locales ont bougé
/// depuis la dernière synchro ; elle n'est ni envoyée ni journalisée.
String snapshotFingerprint(Snapshot snapshot) {
  final canonical = Snapshot(
    exportedAt: DateTime.utc(1970),
    deviceId: '',
    categories: snapshot.categories,
    people: snapshot.people,
    transactions: snapshot.transactions,
    debts: snapshot.debts,
    repayments: snapshot.repayments,
  );
  // FNV-1a 64 bits : suffisant pour détecter un changement, sans dépendance.
  var hash = 0xcbf29ce484222325;
  for (final byte in canonical.toBytes()) {
    hash = (hash ^ byte) * 0x100000001b3;
  }
  return hash.toUnsigned(64).toRadixString(16).padLeft(16, '0');
}
