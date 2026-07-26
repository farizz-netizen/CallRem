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
    _sendFlutterReadyHandshake();
  }

  static final NativeAlarmService instance = NativeAlarmService._();

  static const MethodChannel _channel =
      MethodChannel('com.example.callrem/alarm_scheduler');

  String? _pendingReminderId;

  Future<void> _sendFlutterReadyHandshake() async {
    bool success = false;
    int attempts = 0;
    while (!success && attempts < 3) {
      attempts++;
      try {
        debugPrint("====> NativeAlarmService: Sending 'flutterReady' to native (Attempt $attempts)...");
        await _channel.invokeMethod('flutterReady');
        debugPrint("====> NativeAlarmService: Successfully sent 'flutterReady' to native Android layer.");
        success = true;
      } catch (e) {
        debugPrint("====> NativeAlarmService: 'flutterReady' handshake error: $e. Retrying in 500ms...");
        await Future.delayed(const Duration(milliseconds: 500));
      }
    }
  }

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    debugPrint("====> NativeAlarmService: Received MethodCall from native: '${call.method}' with args: ${call.arguments}");
    if (call.method == "onAlarmTriggered") {
      if (call.arguments is Map) {
        final map = call.arguments as Map;
        final String? reminderId = map['reminderId'] as String?;
        final bool isLocked = (map['isLocked'] as bool?) ?? false;
        if (reminderId != null && reminderId.isNotEmpty) {
          _processAlarm(reminderId, isLocked: isLocked);
        }
      } else if (call.arguments is String) {
        final String reminderId = call.arguments as String;
        _processAlarm(reminderId, isLocked: false);
      }
    }
  }

  /// Processes an alarm trigger payload immediately by updating AlarmService session state.
  void _processAlarm(String reminderId, {bool isLocked = false}) {
    debugPrint("NativeAlarmService: Dispatching alarm for ID: $reminderId (isLocked: $isLocked) to AlarmService...");
    final reminder = ReminderRepository.instance.getReminder(reminderId);
    if (reminder != null) {
      AlarmService.instance.startAlarm(reminder, isLocked: isLocked);
      _pendingReminderId = null;
    } else {
      debugPrint("NativeAlarmService WARNING: Reminder $reminderId not found in repository. Storing in pending queue...");
      _pendingReminderId = reminderId;
    }
  }

  /// Processes any queued alarm event that arrived before the repository was loaded.
  Future<void> processPendingAlarm() async {
    debugPrint("====> NativeAlarmService: processPendingAlarm() CALLED by Dart layer");
    if (_pendingReminderId != null) {
      final id = _pendingReminderId!;
      _pendingReminderId = null;
      debugPrint("====> NativeAlarmService: Delivering in-memory queued alarm payload: $id");
      _processAlarm(id, isLocked: false);
      return;
    }
    try {
      debugPrint("====> NativeAlarmService: Calling 'getInitialAlarmPayload' on native channel...");
      final nativePayload = await getInitialAlarmPayload();
      debugPrint("====> NativeAlarmService: Native responded to 'getInitialAlarmPayload' with: $nativePayload");
      if (nativePayload != null) {
        String? reminderId;
        bool isLocked = false;
        if (nativePayload is Map) {
          reminderId = nativePayload['reminderId'] as String?;
          isLocked = (nativePayload['isLocked'] as bool?) ?? false;
        } else if (nativePayload is String) {
          reminderId = nativePayload;
        }
        if (reminderId != null && reminderId.isNotEmpty) {
          debugPrint("====> NativeAlarmService: Found pending alarm for reminderId: $reminderId (locked: $isLocked). Calling startAlarm...");
          final reminder = ReminderRepository.instance.getReminder(reminderId);
          if (reminder != null) {
            AlarmService.instance.startAlarm(reminder, isLocked: isLocked);
          } else {
            debugPrint("====> NativeAlarmService: WARNING: Reminder data not found for id: $reminderId");
          }
        }
      }
    } catch (e) {
      debugPrint("====> NativeAlarmService: Error fetching initial alarm payload from native layer: $e");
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
  Future<dynamic> getInitialAlarmPayload() async {
    try {
      final dynamic payload =
          await _channel.invokeMethod('getInitialAlarmPayload');
      return payload;
    } catch (e) {
      debugPrint("NativeAlarmService ERROR: getInitialAlarmPayload failed: $e");
      return null;
    }
  }
}
