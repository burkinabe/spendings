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
}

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
}

final nativeSmsChannelProvider = Provider<NativeSmsChannel>(
  (ref) => const PlatformNativeSmsChannel(),
);
