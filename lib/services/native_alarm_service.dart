import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/reminder_data.dart';
import 'alarm_service.dart';
import 'reminder_repository.dart';

/// Manages the MethodChannel interface to native Android.
///
/// Channel name: `com.example.callrem/alarm_scheduler`
///
/// Startup flow summary
/// ─────────────────────
/// FRESH ENGINE (first cold alarm trigger):
///   1. [AlarmActivity.configureFlutterEngine] registers the channel handler
///      with the reminderId stored natively.
///   2. [main] calls [getInitialAlarmPayload] BEFORE runApp() — returns the
///      reminderId synchronously via the already-registered handler.
///   3. [AlarmService.setSessionBeforeRunApp] primes the session.
///   4. runApp() → CallRemApp → first build → AlarmScreen.
///   5. This singleton's constructor fires (triggered by `NativeAlarmService.instance`
///      in main()) — sends flutterReady for completeness.
///
/// WARM ENGINE (engine cached from MainApplication):
///   1. Engine is already running; main() ran during warm-up with no alarm context.
///   2. [getInitialAlarmPayload] returns null (no alarm at warm-up time).
///   3. runApp() → AppShell builds (no alarm yet).
///   4. [AlarmActivity.configureFlutterEngine] runs → immediately invokes
///      "onAlarmTriggered" via the channel.
///   5. [_handleMethodCall] fires → [_processAlarm] → [AlarmService.startAlarm].
///   6. [ValueListenableBuilder] rebuilds → AlarmScreen.
///      (This happens before the first vsync on the new surface, so no AppShell
///      frame is visible.)
class NativeAlarmService {
  NativeAlarmService._() {
    _channel.setMethodCallHandler(_handleMethodCall);
    // Send flutterReady once — AlarmActivity uses it as a signal to deliver the
    // payload on the fresh-engine path when getInitialAlarmPayload is not used.
    _sendFlutterReadyOnce();
  }

  static final NativeAlarmService instance = NativeAlarmService._();

  static const MethodChannel _channel =
      MethodChannel('com.example.callrem/alarm_scheduler');

  String? _pendingReminderId;

  /// Sends "flutterReady" exactly once, with no retry loop.
  /// Failure here is non-fatal — the main() pre-runApp check is the primary path.
  Future<void> _sendFlutterReadyOnce() async {
    try {
      debugPrint("NativeAlarmService: sending 'flutterReady'");
      await _channel.invokeMethod('flutterReady');
      debugPrint("NativeAlarmService: 'flutterReady' acknowledged");
    } catch (e) {
      // Normal on normal app launches (no AlarmActivity to respond).
      debugPrint("NativeAlarmService: 'flutterReady' not acknowledged (normal launch): $e");
    }
  }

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
