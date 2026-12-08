import 'dart:async';

import 'package:spendings/features/reminders/data/reminder_scheduler.dart';

/// Planificateur de test : garde en mémoire ce qui serait programmé.
class FakeReminderScheduler implements ReminderScheduler {
  FakeReminderScheduler({this.grant = true, this.hasGrant = true});

  /// Réponse à la demande de permission.
  bool grant;

  /// Permission actuellement accordée dans le système.
  bool hasGrant;

  List<ScheduledReminder> scheduled = [];
  int replaceCalls = 0;
  int cancelCalls = 0;
  int permissionRequests = 0;
  String? channelName;
  String? launchPayload;
  final tapController = StreamController<String>.broadcast();

  @override
  bool get supported => true;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    if (grant) hasGrant = true;
    return grant;
  }

  @override
  Future<bool> hasPermission() async => hasGrant;

  @override
  Future<void> replaceAll(
    List<ScheduledReminder> reminders, {
    required String channelName,
  }) async {
    replaceCalls++;
    this.channelName = channelName;
    scheduled = List.of(reminders);
  }

  @override
  Future<void> cancelAll() async {
    cancelCalls++;
    scheduled = [];
  }

  @override
  Future<String?> takeLaunchPayload() async {
    final payload = launchPayload;
    launchPayload = null;
    return payload;
  }

  @override
  Stream<String> get taps => tapController.stream;
}
