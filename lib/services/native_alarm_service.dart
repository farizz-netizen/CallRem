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

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    debugPrint("NativeAlarmService: Received native MethodCall '${call.method}'");
    if (call.method == "onAlarmTriggered") {
      final String? reminderId = call.arguments as String?;
      if (reminderId != null && reminderId.isNotEmpty) {
        debugPrint("NativeAlarmService: Processing onAlarmTriggered for ID: $reminderId");
        final reminder = ReminderRepository.instance.getReminder(reminderId);
        if (reminder != null) {
          AlarmService.instance.startAlarm(reminder);
        } else {
          debugPrint("NativeAlarmService WARNING: Reminder $reminderId not found in repository.");
        }
      }
    }
  }

  /// Schedules an exact alarm using native Android `AlarmManager.setExactAndAllowWhileIdle`.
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
          "NativeAlarmService: Scheduled exact alarm for '${reminder.title}' at $scheduledDate");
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
