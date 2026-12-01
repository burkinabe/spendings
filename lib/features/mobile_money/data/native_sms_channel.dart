import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Un SMS Mobile Money mis en file par le récepteur natif (D3 de
/// l'étape 4.7).
class QueuedSms {
  const QueuedSms({
    required this.id,
    required this.sender,
    required this.body,
    required this.receivedAt,
  });

  factory QueuedSms.fromMap(Map<Object?, Object?> map) => QueuedSms(
    id: map['id']! as String,
    sender: map['sender']! as String,
    body: map['body']! as String,
    receivedAt: DateTime.fromMillisecondsSinceEpoch(
      (map['receivedAt']! as num).toInt(),
      isUtc: true,
    ),
  );

  final String id;
  final String sender;
  final String body;

  /// Réception, en UTC.
  final DateTime receivedAt;
}

/// Position de lecture de la boîte de réception : dernier SMS renvoyé,
/// dans l'ordre `(date, _id)` (D4 de l'étape 4.8).
class InboxCursor {
  const InboxCursor({required this.date, required this.id});

  /// Date du SMS, en millisecondes UTC.
  final int date;
  final int id;

  @override
  bool operator ==(Object other) =>
      other is InboxCursor && other.date == date && other.id == id;

  @override
  int get hashCode => Object.hash(date, id);

  @override
  String toString() => 'InboxCursor($date, $id)';
}

/// Un ancien SMS Mobile Money lu dans la boîte de réception.
class InboxSms {
  const InboxSms({
    required this.id,
    required this.sender,
    required this.body,
    required this.receivedAt,
  });

  factory InboxSms.fromMap(Map<Object?, Object?> map) => InboxSms(
    id: (map['id']! as num).toInt(),
    sender: map['sender']! as String,
    body: map['body']! as String,
    receivedAt: DateTime.fromMillisecondsSinceEpoch(
      (map['receivedAt']! as num).toInt(),
      isUtc: true,
    ),
  );

  final int id;
  final String sender;
  final String body;

  /// Réception, en UTC.
  final DateTime receivedAt;
}

/// Une page de la boîte de réception : [next] est `null` quand la période
/// est entièrement lue ; [scanned] compte tous les SMS parcourus.
class InboxPage {
  const InboxPage({
    required this.messages,
    required this.next,
    required this.scanned,
  });

  factory InboxPage.fromMap(Map<Object?, Object?> map) {
    final nextDate = map['nextDate'] as num?;
    final nextId = map['nextId'] as num?;
    return InboxPage(
      messages: [
        for (final m in map['messages']! as List<Object?>)
          InboxSms.fromMap(m! as Map<Object?, Object?>),
      ],
      next: nextDate != null && nextId != null
          ? InboxCursor(date: nextDate.toInt(), id: nextId.toInt())
          : null,
      scanned: (map['scanned']! as num).toInt(),
    );
  }

  final List<InboxSms> messages;
  final InboxCursor? next;
  final int scanned;
}

/// Accès au récepteur et à la file natifs (D4 de l'étape 4.7). Remplacé par
/// un faux dans les tests ; jamais appelé hors Android (D9).
abstract interface class NativeSmsChannel {
  /// Active ou désactive le récepteur `SMS_RECEIVED` (composant Android).
  Future<void> setReceiverEnabled(bool enabled);

  Future<bool> isReceiverEnabled();

  /// SMS en attente, du plus ancien au plus récent.
  Future<List<QueuedSms>> pending();

  /// Retire de la file les SMS traités.
  Future<void> acknowledge(List<String> ids);

  /// Vide la file (désactivation, D7).
  Future<void> clear();

  /// Un événement à chaque SMS mis en file pendant que l'app tourne.
  Stream<void> get queued;

  /// Une page d'anciens SMS Mobile Money reçus dans `[from, to[`, après
  /// [after] (étape 4.8). Lève une [PlatformException] `permission_denied`
  /// si `READ_SMS` n'est pas accordée.
  Future<InboxPage> readInbox({
    required DateTime from,
    required DateTime to,
    InboxCursor? after,
    int limit = inboxPageSize,
  });
}

/// Taille d'une page de la boîte de réception (D4 de l'étape 4.8).
const inboxPageSize = 200;

/// Implémentation par `MethodChannel` / `EventChannel`
/// (`MobileMoneySmsChannel.kt`).
class PlatformNativeSmsChannel implements NativeSmsChannel {
  const PlatformNativeSmsChannel();

  static const _methods = MethodChannel('spendings/mobile_money_sms');
  static const _events = EventChannel('spendings/mobile_money_sms/events');

  @override
  Future<void> setReceiverEnabled(bool enabled) =>
      _methods.invokeMethod<void>('setReceiverEnabled', {'enabled': enabled});

  @override
  Future<bool> isReceiverEnabled() async =>
      await _methods.invokeMethod<bool>('isReceiverEnabled') ?? false;

  @override
  Future<List<QueuedSms>> pending() async {
    final raw = await _methods.invokeListMethod<Object?>('pending') ?? [];
    return [
      for (final entry in raw)
        QueuedSms.fromMap(entry! as Map<Object?, Object?>),
    ];
  }

  @override
  Future<void> acknowledge(List<String> ids) =>
      _methods.invokeMethod<void>('acknowledge', {'ids': ids});

  @override
  Future<void> clear() => _methods.invokeMethod<void>('clear');

  @override
  Stream<void> get queued => _events.receiveBroadcastStream();

  @override
  Future<InboxPage> readInbox({
    required DateTime from,
    required DateTime to,
    InboxCursor? after,
    int limit = inboxPageSize,
  }) async {
    final raw = await _methods.invokeMapMethod<Object?, Object?>('readInbox', {
      'fromMs': from.millisecondsSinceEpoch,
      'toMs': to.millisecondsSinceEpoch,
      'afterDate': after?.date,
      'afterId': after?.id,
      'limit': limit,
    });
    return InboxPage.fromMap(raw ?? const {'messages': [], 'scanned': 0});
  }
}

final nativeSmsChannelProvider = Provider<NativeSmsChannel>(
  (ref) => const PlatformNativeSmsChannel(),
);
