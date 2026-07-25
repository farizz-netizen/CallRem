import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'alarm_service.dart';

/// Service managing communication with native Android WindowManager overlay channel.
class OverlayService {
  OverlayService._();

  static final OverlayService instance = OverlayService._();

  static const MethodChannel _channel =
      MethodChannel('com.example.callrem/overlay');

  bool _initialized = false;

  /// Initializes the method channel callback listener.
  void init() {
    if (_initialized) return;
    _initialized = true;

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onOverlayAction') {
        final action = call.arguments as String?;
        debugPrint("OverlayService: Received native overlay action: $action");
        if (action == 'answer') {
          await AlarmService.instance.answer();
        } else if (action == 'decline') {
          await AlarmService.instance.decline();
        } else if (action == 'snooze') {
          await AlarmService.instance.snooze();
        }
      }
    });
  }

  /// Checks whether SYSTEM_ALERT_WINDOW ("Display over other apps") permission is granted.
  Future<bool> checkPermission() async {
    try {
      final bool granted =
          await _channel.invokeMethod('checkOverlayPermission');
      return granted;
    } catch (e) {
      debugPrint("OverlayService: checkPermission error: $e");
      return false;
    }
  }

  /// Opens Android System Settings page to grant "Display over other apps" permission.
  Future<void> requestPermission() async {
    try {
      await _channel.invokeMethod('requestOverlayPermission');
    } catch (e) {
      debugPrint("OverlayService: requestPermission error: $e");
    }
  }

  /// Shows the native full-screen incoming alarm overlay above all apps.
  Future<bool> showOverlay({
    required String title,
    required String description,
    required String category,
  }) async {
    try {
      final bool success = await _channel.invokeMethod('showOverlay', {
        'title': title,
        'description': description,
        'category': category,
      });
      return success;
    } catch (e) {
      debugPrint("OverlayService: showOverlay error: $e");
      return false;
    }
  }

  /// Immediately removes the native overlay from WindowManager.
  Future<void> hideOverlay() async {
    try {
      await _channel.invokeMethod('hideOverlay');
    } catch (e) {
      debugPrint("OverlayService: hideOverlay error: $e");
    }
  }
}
