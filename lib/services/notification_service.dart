/// Local notification scheduling service for the CallRem app.
library;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'package:flutter/material.dart';
import '../models/reminder_data.dart';
import 'native_alarm_service.dart';
import 'reminder_repository.dart';

/// Top-level background notification response callback required by flutter_local_notifications.
@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse response) {
  debugPrint('NotificationService: Background notification response: ${response.payload}');
  if (response.payload != null && response.payload!.isNotEmpty) {
    NotificationService.instance._onNotificationTapped(response);
  }
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialised = false;

  //──────────────────────────────────────────────────────────────
  // Init
  //──────────────────────────────────────────────────────────────

  Future<void> init() async {
    tz.initializeTimeZones();
    final String timeZoneName = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timeZoneName));

    debugPrint("NotificationService: Initialized timezone: ${tz.local.name}");

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    _initialised = true;
  }

  /// Checks if the app was launched by tapping a flutter_local_notification.
  /// The native AlarmReceiver launch path is handled by processPendingAlarm() in AppShell.
  Future<void> checkLaunchNotification() async {
    if (!_initialised) return;

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails != null && launchDetails.didNotificationLaunchApp) {
      final response = launchDetails.notificationResponse;
      if (response != null &&
          response.payload != null &&
          response.payload!.isNotEmpty) {
        _onNotificationTapped(response);
      }
    }
  }

  void _onNotificationTapped(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    _handleNotificationPayload(payload);
  }

  Future<void> _handleNotificationPayload(String payload) async {
    try {
      final reminder = ReminderRepository.instance.reminders.value.firstWhere(
        (r) => r.id == payload,
      );
      // Setting the AlarmService session is sufficient — the root
      // ValueListenableBuilder in CallRemApp will switch to AlarmScreen.
      NativeAlarmService.instance.processAlarmById(reminder.id);
    } catch (e) {
      debugPrint("NotificationService: Reminder $payload not found (maybe deleted).");
    }
  }

  //──────────────────────────────────────────────────────────────
  // Permissions
  //──────────────────────────────────────────────────────────────

  Future<bool> requestPermissions() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    if (android != null) {
      final granted = await android.requestNotificationsPermission();
      return granted ?? false;
    }

    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();

    if (ios != null) {
      final granted = await ios.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );

      return granted ?? false;
    }

    return false;
  }

  //──────────────────────────────────────────────────────────────
  // Schedule
  //──────────────────────────────────────────────────────────────

  Future<void> scheduleReminder(ReminderData reminder) async {
    if (!_initialised) {
      debugPrint("NotificationService: not initialised");
      return;
    }

    final scheduledDate = _toTZDateTime(reminder);

    if (scheduledDate.isBefore(tz.TZDateTime.now(tz.local))) {
      debugPrint("NotificationService: Reminder is in the past. Skipped scheduling for ${reminder.title}.");
      return;
    }

    debugPrint("NotificationService: Scheduling '${reminder.title}' for $scheduledDate");

    // Schedule native Android exact AlarmManager trigger (for direct AlarmActivity launch)
    await NativeAlarmService.instance.scheduleAlarm(reminder);
  }
    //──────────────────────────────────────────────────────────────
  // Cancel
  //──────────────────────────────────────────────────────────────

  Future<void> cancelReminder(String reminderId) async {
    if (!_initialised) return;

    await NativeAlarmService.instance.cancelAlarm(reminderId);
    await _plugin.cancel(_idFromString(reminderId));
  }

  Future<void> cancelAll() async {
    if (!_initialised) return;

    await _plugin.cancelAll();
  }

  //──────────────────────────────────────────────────────────────
  // Helpers
  //──────────────────────────────────────────────────────────────

  tz.TZDateTime _toTZDateTime(ReminderData reminder) {
    return tz.TZDateTime(
      tz.local,
      reminder.date.year,
      reminder.date.month,
      reminder.date.day,
      reminder.time.hour,
      reminder.time.minute,
    );
  }

  int _idFromString(String id) =>
      id.hashCode.abs() % 0x7FFFFFFF;
}