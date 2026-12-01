import 'dart:async';

import 'package:spendings/features/mobile_money/data/native_sms_channel.dart';
import 'package:spendings/features/mobile_money/data/parsers/mobile_money_sms_parser.dart';

/// Un SMS de la fausse boîte de réception (tous expéditeurs).
class FakeInboxRow {
  FakeInboxRow(this.id, this.address, this.body, this.date);

  final int id;
  final String address;
  final String body;
  final DateTime date;
}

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

  /// Fausse boîte de réception, lue par [readInbox] comme le code natif :
  /// période, ordre `(date, id)`, expéditeurs Mobile Money seulement.
  final inbox = <FakeInboxRow>[];

  /// Si non nul, levé par [readInbox] à l'appel numéro [readErrorAtCall]
  /// (1 = premier appel).
  Object? readError;
  int readErrorAtCall = 1;
  int readCalls = 0;
  final readLimits = <int>[];

  /// Retient `readInbox()` jusqu'à ce que le test la libère.
  Completer<void>? readGate;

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

  @override
  Future<InboxPage> readInbox({
    required DateTime from,
    required DateTime to,
    InboxCursor? after,
    int limit = inboxPageSize,
  }) async {
    readCalls++;
    readLimits.add(limit);
    if (readGate case final g?) await g.future;
    if (readError case final e? when readCalls >= readErrorAtCall) throw e;
    final fromMs = from.millisecondsSinceEpoch;
    final toMs = to.millisecondsSinceEpoch;
    final rows =
        inbox.where((r) {
          final d = r.date.millisecondsSinceEpoch;
          if (d < fromMs || d >= toMs) return false;
          if (after == null) return true;
          return d > after.date || (d == after.date && r.id > after.id);
        }).toList()..sort((a, b) {
          final byDate = a.date.compareTo(b.date);
          return byDate != 0 ? byDate : a.id.compareTo(b.id);
        });
    final kept = <InboxSms>[];
    var scanned = 0;
    for (final r in rows) {
      scanned++;
      if (!isMobileMoneySender(r.address)) continue;
      kept.add(
        InboxSms(
          id: r.id,
          sender: r.address,
          body: r.body,
          receivedAt: r.date.toUtc(),
        ),
      );
      if (kept.length == limit) {
        return InboxPage(
          messages: kept,
          next: InboxCursor(date: r.date.millisecondsSinceEpoch, id: r.id),
          scanned: scanned,
        );
      }
    }
    return InboxPage(messages: kept, next: null, scanned: scanned);
  }
}
