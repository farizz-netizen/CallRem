/// Local notification scheduling service for the CallRem app.
library;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'package:flutter/material.dart';
import '../main.dart';
import '../models/reminder_category.dart';
import '../models/reminder_data.dart';
import '../screens/alarm_screen.dart';
import 'alarm_service.dart';
import 'native_alarm_service.dart';
import 'overlay_service.dart';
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

  /// Checks if the app was launched by tapping a notification or triggering a full-screen intent.
  /// Should be called after the main navigator widget tree is mounted.
  Future<void> checkLaunchNotification() async {
    if (!_initialised) return;

    // First check if native Android AlarmReceiver directly launched the app
    final nativePayload =
        await NativeAlarmService.instance.getInitialAlarmPayload();
    if (nativePayload != null && nativePayload.isNotEmpty) {
      debugPrint(
          "NotificationService: Processing native alarm direct launch payload: $nativePayload");
      _handleNotificationPayload(nativePayload);
      return;
    }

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
    // Wait for the navigator to be ready if it's a cold boot.
    int retries = 0;
    while (globalNavigatorKey.currentState == null && retries < 20) {
      await Future.delayed(const Duration(milliseconds: 100));
      retries++;
    }

    final state = globalNavigatorKey.currentState;
    if (state == null) {
      debugPrint("NotificationService: Navigator not ready, dropping tap for $payload");
      return;
    }

    try {
      final reminder = ReminderRepository.instance.reminders.value.firstWhere(
        (r) => r.id == payload,
      );

      // Initiate central AlarmService session (ringtone, vibration, wakelock, timer)
      AlarmService.instance.startAlarm(reminder);

      // Check if SYSTEM_ALERT_WINDOW permission is granted for native overlay display
      final hasOverlayPermission =
          await OverlayService.instance.checkPermission();
      bool overlayShown = false;

      if (hasOverlayPermission) {
        overlayShown = await OverlayService.instance.showOverlay(
          title: reminder.title,
          description: reminder.description,
          category: reminder.category.label,
        );
      }

      // If native overlay was not displayed, fall back to pushing AlarmScreen via Flutter Navigator
      if (!overlayShown) {
        state.push(
          MaterialPageRoute(
            builder: (_) => AlarmScreen(reminder: reminder),
            fullscreenDialog: true,
          ),
        );
      }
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