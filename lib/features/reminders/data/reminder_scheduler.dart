import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Un rappel prêt à programmer : texte déjà traduit, sans montant (D5).
final class ScheduledReminder {
  const ScheduledReminder({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    required this.payload,
  });

  final int id;

  /// Heure locale de l'envoi.
  final DateTime at;

  final String title;
  final String body;

  /// Identifiant de la dette, rendu quand l'utilisateur touche la
  /// notification (D4).
  final String payload;
}

/// Ce que l'app demande au système de notifications (étape 7.2, D2, D3, D6).
///
/// Interface mince : tout le calcul est ailleurs, ce qui permet de la
/// remplacer par une fausse implémentation dans les tests.
abstract interface class ReminderScheduler {
  /// `false` sur une plateforme sans notifications programmables : la
  /// fonctionnalité est alors masquée (D3).
  bool get supported;

  /// Demande la permission de notification ; `true` si elle est accordée.
  Future<bool> requestPermission();

  /// La permission de notification est actuellement accordée.
  Future<bool> hasPermission();

  /// Annule tous les rappels en attente puis programme [reminders] (D2).
  ///
  /// [channelName] : nom (traduit) du canal de notification Android.
  Future<void> replaceAll(
    List<ScheduledReminder> reminders, {
    required String channelName,
  });

  /// Annule tous les rappels en attente.
  Future<void> cancelAll();

  /// Dette de la notification qui a lancé l'app à froid, une seule fois.
  Future<String?> takeLaunchPayload();

  /// Dettes des notifications touchées pendant que l'app tourne.
  Stream<String> get taps;
}

/// Plateforme sans rappels (tests, bureau, web).
class UnsupportedReminderScheduler implements ReminderScheduler {
  const UnsupportedReminderScheduler();

  @override
  bool get supported => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<bool> hasPermission() async => false;

  @override
  Future<void> replaceAll(
    List<ScheduledReminder> reminders, {
    required String channelName,
  }) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<String?> takeLaunchPayload() async => null;

  @override
  Stream<String> get taps => const Stream.empty();
}

/// Adaptateur de `flutter_local_notifications` (Android et iOS).
class LocalNotificationsScheduler implements ReminderScheduler {
  LocalNotificationsScheduler({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final _taps = StreamController<String>.broadcast();
  Future<void>? _initialized;

  static const _channelId = 'due_reminders';

  @override
  bool get supported => true;

  @override
  Stream<String> get taps => _taps.stream;

  Future<void> _init() => _initialized ??= _initialize();

  Future<void> _initialize() async {
    tz_data.initializeTimeZones();
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // Aucune demande à l'initialisation : la permission est demandée à
        // l'activation du réglage seulement (D3).
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        if (response.payload case final payload? when payload.isNotEmpty) {
          _taps.add(payload);
        }
      },
    );
  }

  @override
  Future<bool> requestPermission() async {
    await _init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(alert: true) ?? false;
  }

  @override
  Future<bool> hasPermission() async {
    await _init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.areNotificationsEnabled() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    final options = await ios?.checkPermissions();
    return options?.isAlertEnabled ?? false;
  }

  @override
  Future<void> replaceAll(
    List<ScheduledReminder> reminders, {
    required String channelName,
  }) async {
    await _init();
    await _plugin.cancelAllPendingNotifications();
    for (final reminder in reminders) {
      await _plugin.zonedSchedule(
        id: reminder.id,
        title: reminder.title,
        body: reminder.body,
        scheduledDate: tz.TZDateTime.from(reminder.at, tz.local),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            channelName,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: reminder.payload,
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    await _init();
    await _plugin.cancelAllPendingNotifications();
  }

  @override
  Future<String?> takeLaunchPayload() async {
    await _init();
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    final payload = details?.notificationResponse?.payload;
    return payload == null || payload.isEmpty ? null : payload;
  }
}

/// Le planificateur de la plateforme (D3) : les rappels n'existent que sur
/// Android et iOS ; les tests le remplacent.
final reminderSchedulerProvider = Provider<ReminderScheduler>((ref) {
  final supported =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  return supported
      ? LocalNotificationsScheduler()
      : const UnsupportedReminderScheduler();
});
