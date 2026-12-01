import 'dart:async';

import 'package:spendings/features/mobile_money/data/native_sms_channel.dart';

/// Faux récepteur natif : une file en mémoire et un interrupteur.
class FakeNativeSmsChannel implements NativeSmsChannel {
  final queue = <QueuedSms>[];
  bool receiverEnabled = false;

  /// Si non nul, levé par `pending()` (canal indisponible…).
  Object? pendingError;

  int pendingCalls = 0;
  int clearCalls = 0;
  final enabledHistory = <bool>[];
  final acknowledged = <String>[];

  /// Retient `pending()` jusqu'à ce que le test la libère.
  Completer<void>? gate;

  final _queued = StreamController<void>.broadcast();
  var _nextId = 0;

  /// Simule la réception d'un SMS par le récepteur natif.
  void receive(String sender, String body, DateTime receivedAt) {
    queue.add(
      QueuedSms(
        id: 'q${_nextId++}',
        sender: sender,
        body: body,
        receivedAt: receivedAt.toUtc(),
      ),
    );
    _queued.add(null);
  }

  @override
  Future<void> setReceiverEnabled(bool enabled) async {
    receiverEnabled = enabled;
    enabledHistory.add(enabled);
  }

  @override
  Future<bool> isReceiverEnabled() async => receiverEnabled;

  @override
  Future<List<QueuedSms>> pending() async {
    pendingCalls++;
    if (gate case final g?) await g.future;
    if (pendingError case final e?) throw e;
    return List.of(queue);
  }

  @override
  Future<void> acknowledge(List<String> ids) async {
    acknowledged.addAll(ids);
    queue.removeWhere((sms) => ids.contains(sms.id));
  }

  @override
  Future<void> clear() async {
    clearCalls++;
    queue.clear();
  }

  @override
  Stream<void> get queued => _queued.stream;
}
