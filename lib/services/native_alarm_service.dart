import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/reminder_data.dart';
import 'alarm_service.dart';
import 'reminder_repository.dart';

/// Manages the MethodChannel interface to native Android.
///
/// Channel name: `com.example.callrem/alarm_scheduler`
///
/// Startup flow (FRESH engine — the only path)
/// ──────────────────────────────────────────────
/// 1. AlarmActivity.configureFlutterEngine() registers the MethodChannel handler
///    with the reminderId stored natively.
/// 2. [main] calls [getInitialAlarmPayload] BEFORE runApp() — the handler
///    returns the reminderId synchronously.
/// 3. [AlarmService.setSessionBeforeRunApp] primes the session.
/// 4. runApp() → CallRemApp → first build → AlarmScreen.
///    AppShell / HomePage are NEVER built during an alarm launch.
///
/// Note: The pre-warm engine path (where main() ran without alarm context and
/// AppShell built first) has been removed. MainApplication.warmFlutterEngine()
/// no longer exists. This eliminates the 1-second HomePage flash.
class NativeAlarmService {
  NativeAlarmService._() {
    _channel.setMethodCallHandler(_handleMethodCall);
    // No flutterReady send needed — the warm-engine push path is gone.
    // Dart pulls the alarm payload synchronously via getInitialAlarmPayload()
    // before runApp(), so AlarmScreen is always the first rendered frame.
  }

  static final NativeAlarmService instance = NativeAlarmService._();

  static const MethodChannel _channel =
      MethodChannel('com.example.callrem/alarm_scheduler');

  String? _pendingReminderId;

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    debugPrint("NativeAlarmService: ← '${call.method}' args=${call.arguments}");
    if (call.method == "onAlarmTriggered") {
      if (call.arguments is Map) {
        final map = call.arguments as Map;
        final String? reminderId = map['reminderId'] as String?;
        final bool isLocked = (map['isLocked'] as bool?) ?? false;
        if (reminderId != null && reminderId.isNotEmpty) {
          _processAlarm(reminderId, isLocked: isLocked);
        }
      } else if (call.arguments is String) {
        _processAlarm(call.arguments as String, isLocked: false);
      }
    }
  }

  /// Public entry point for notification-tap based alarm triggers.
  void processAlarmById(String reminderId, {bool isLocked = false}) {
    _processAlarm(reminderId, isLocked: isLocked);
  }

  /// Resolves the reminder from the repository and starts the alarm session.
  void _processAlarm(String reminderId, {bool isLocked = false}) {
    debugPrint("NativeAlarmService: _processAlarm($reminderId, locked=$isLocked)");
    final reminder = ReminderRepository.instance.getReminder(reminderId);
    if (reminder != null) {
      AlarmService.instance.startAlarm(reminder, isLocked: isLocked);
      _pendingReminderId = null;
    } else {
      debugPrint("NativeAlarmService: WARNING — reminder '$reminderId' not found, storing pending");
      _pendingReminderId = reminderId;
    }
  }

  /// Called by [AppShell] once mounted, as a safety net for the warm-engine case
  /// where the MethodChannel "onAlarmTriggered" arrived after AppShell built.
  /// Resolves any pending alarm that arrived before the repository was ready.
  Future<void> processPendingAlarm() async {
    debugPrint("NativeAlarmService: processPendingAlarm()");
    if (_pendingReminderId != null) {
      final id = _pendingReminderId!;
      _pendingReminderId = null;
      debugPrint("NativeAlarmService: delivering pending alarm $id");
      _processAlarm(id);
    }
  }

  // ── Native channel calls (called by Flutter to talk to Android) ──────────

  /// Called by [main] BEFORE runApp() to synchronously prime [AlarmSession].
  /// Returns the alarm payload if this is an alarm launch, null otherwise.
  Future<dynamic> getInitialAlarmPayload() async {
    try {
      final dynamic payload = await _channel.invokeMethod('getInitialAlarmPayload');
      debugPrint("NativeAlarmService: getInitialAlarmPayload → $payload");
      return payload;
    } catch (e) {
      debugPrint("NativeAlarmService: getInitialAlarmPayload error: $e");
      return null;
    }
  }

  /// Schedules an exact alarm via native Android AlarmManager.setAlarmClock.
  Future<bool> scheduleAlarm(ReminderData reminder) async {
    final scheduledDate = DateTime(
      reminder.date.year,
      reminder.date.month,
      reminder.date.day,
      reminder.time.hour,
      reminder.time.minute,
    );
    try {
      final bool success = await _channel.invokeMethod('scheduleAlarm', {
        'reminderId': reminder.id,
        'title': reminder.title,
        'description': reminder.description,
        'triggerTimeMillis': scheduledDate.millisecondsSinceEpoch,
        'ringtone': reminder.ringtone,
      });
      debugPrint("NativeAlarmService: scheduled '${reminder.title}' at $scheduledDate");
      return success;
    } catch (e) {
      debugPrint("NativeAlarmService ERROR: scheduleAlarm failed: $e");
      return false;
    }
  }

  /// Cancels a scheduled alarm in native AlarmManager.
  Future<void> cancelAlarm(String reminderId) async {
    try {
      await _channel.invokeMethod('cancelAlarm', {'reminderId': reminderId});
    } catch (e) {
      debugPrint("NativeAlarmService ERROR: cancelAlarm failed: $e");
    }
  }

  /// Stops the native AlarmForegroundService.
  Future<void> stopNativeService() async {
    try {
      await _channel.invokeMethod('stopNativeService');
    } catch (e) {
      debugPrint("NativeAlarmService ERROR: stopNativeService: $e");
    }
  }

  /// Signals native Android to stop AlarmForegroundService and dismiss AlarmActivity.
  Future<void> dismissAlarmActivity() async {
    try {
      await _channel.invokeMethod('dismissAlarmActivity');
    } catch (e) {
      debugPrint("NativeAlarmService ERROR: dismissAlarmActivity: $e");
    }
  }
}
