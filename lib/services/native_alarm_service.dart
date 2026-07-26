import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/reminder_data.dart';
import 'alarm_service.dart';
import 'reminder_repository.dart';

/// Service managing MethodChannel interface (`com.example.callrem/alarm_scheduler`)
/// for native Android AlarmManager exact scheduling and direct activity launches.
class NativeAlarmService {
  NativeAlarmService._() {
    _channel.setMethodCallHandler(_handleMethodCall);
  }

  static final NativeAlarmService instance = NativeAlarmService._();

  static const MethodChannel _channel =
      MethodChannel('com.example.callrem/alarm_scheduler');

  String? _pendingReminderId;

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    debugPrint("NativeAlarmService: Received native MethodCall '${call.method}' with args: ${call.arguments}");
    if (call.method == "onAlarmTriggered") {
      final String? reminderId = call.arguments as String?;
      if (reminderId != null && reminderId.isNotEmpty) {
        _processAlarm(reminderId);
      }
    }
  }

  /// Processes an alarm trigger payload immediately by updating AlarmService session state.
  void _processAlarm(String reminderId) {
    debugPrint("NativeAlarmService: Dispatching alarm for ID: $reminderId to AlarmService...");
    final reminder = ReminderRepository.instance.getReminder(reminderId);
    if (reminder != null) {
      AlarmService.instance.startAlarm(reminder);
      _pendingReminderId = null;
    } else {
      debugPrint("NativeAlarmService WARNING: Reminder $reminderId not found in repository. Storing in pending queue...");
      _pendingReminderId = reminderId;
    }
  }

  /// Processes any queued alarm event that arrived before the repository was loaded.
  Future<void> processPendingAlarm() async {
    if (_pendingReminderId != null) {
      final id = _pendingReminderId!;
      _pendingReminderId = null;
      debugPrint("NativeAlarmService: Delivering in-memory queued alarm payload: $id");
      _processAlarm(id);
      return;
    }

    final nativePayload = await getInitialAlarmPayload();
    if (nativePayload != null && nativePayload.isNotEmpty) {
      debugPrint("NativeAlarmService: Delivering native initial intent payload: $nativePayload");
      _processAlarm(nativePayload);
    }
  }

  /// Schedules an exact alarm using native Android `AlarmManager.setAlarmClock`.
  Future<bool> scheduleAlarm(ReminderData reminder) async {
    final scheduledDate = DateTime(
      reminder.date.year,
      reminder.date.month,
      reminder.date.day,
      reminder.time.hour,
      reminder.time.minute,
    );

    final triggerTimeMillis = scheduledDate.millisecondsSinceEpoch;

    try {
      final bool success = await _channel.invokeMethod('scheduleAlarm', {
        'reminderId': reminder.id,
        'title': reminder.title,
        'description': reminder.description,
        'triggerTimeMillis': triggerTimeMillis,
        'ringtone': reminder.ringtone,
      });
      debugPrint(
          "NativeAlarmService: Scheduled exact setAlarmClock for '${reminder.title}' at $scheduledDate");
      return success;
    } catch (e) {
      debugPrint("NativeAlarmService ERROR: scheduleAlarm failed: $e");
      return false;
    }
  }

  /// Cancels an exact alarm scheduled in native Android `AlarmManager`.
  Future<void> cancelAlarm(String reminderId) async {
    try {
      await _channel.invokeMethod('cancelAlarm', {
        'reminderId': reminderId,
      });
      debugPrint("NativeAlarmService: Cancelled alarm for ID: $reminderId");
    } catch (e) {
      debugPrint("NativeAlarmService ERROR: cancelAlarm failed: $e");
    }
  }

  /// Stops native foreground service notification.
  Future<void> stopNativeService() async {
    try {
      await _channel.invokeMethod('stopNativeService');
    } catch (e) {
      debugPrint("NativeAlarmService ERROR: stopNativeService failed: $e");
    }
  }

  /// Signals native Android layer to stop alarm foreground service and dismiss AlarmActivity.
  Future<void> dismissAlarmActivity() async {
    try {
      await _channel.invokeMethod('dismissAlarmActivity');
    } catch (e) {
      debugPrint("NativeAlarmService ERROR: dismissAlarmActivity failed: $e");
    }
  }

  /// Retrieves initial alarm payload if app was launched directly by native AlarmReceiver.
  Future<String?> getInitialAlarmPayload() async {
    try {
      final String? payload =
          await _channel.invokeMethod('getInitialAlarmPayload');
      return payload;
    } catch (e) {
      debugPrint("NativeAlarmService ERROR: getInitialAlarmPayload failed: $e");
      return null;
    }
  }
}
