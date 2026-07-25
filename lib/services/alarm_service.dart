import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:vibration/vibration.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../main.dart';
import '../models/reminder_data.dart';
import '../models/repeat_option.dart';
import '../screens/alarm_screen.dart';
import 'native_alarm_service.dart';
import 'overlay_service.dart';
import 'reminder_repository.dart';

/// Active alarm session model representing an ongoing ringing alarm.
class AlarmSession {
  final ReminderData reminder;
  final int secondsLeft;

  const AlarmSession({
    required this.reminder,
    required this.secondsLeft,
  });

  AlarmSession copyWith({int? secondsLeft}) {
    return AlarmSession(
      reminder: reminder,
      secondsLeft: secondsLeft ?? this.secondsLeft,
    );
  }
}

/// Central Singleton Service managing active alarm ringing lifecycle.
///
/// Single owner of:
/// - AudioPlayer (ringtone playback)
/// - Vibration
/// - Display WakeLock (keeping screen awake while ringing)
/// - 30-second ringing countdown timer
/// - Active alarm session state
class AlarmService {
  AlarmService._();

  static final AlarmService instance = AlarmService._();

  final AudioPlayer _audioPlayer = AudioPlayer();
  Timer? _timer;

  /// Live notifier holding the current active alarm session, or null if idle.
  final ValueNotifier<AlarmSession?> currentSession =
      ValueNotifier<AlarmSession?>(null);

  bool _isRinging = false;
  bool get isRinging => _isRinging;

  /// Starts an incoming alarm ringing session for [reminder].
  ///
  /// If an alarm is already ringing, it safely terminates the existing session
  /// before initiating the new alarm session.
  Future<void> startAlarm(ReminderData reminder) async {
    // Prevent duplicate triggers for same active reminder
    if (_isRinging && currentSession.value?.reminder.id == reminder.id) {
      debugPrint("AlarmService: Alarm for ${reminder.id} is already ringing.");
      return;
    }

    // Stop any ongoing alarm session clean first
    await stopAlarm();

    _isRinging = true;
    currentSession.value = AlarmSession(reminder: reminder, secondsLeft: 30);
    debugPrint(
        "AlarmService: Starting alarm session for '${reminder.title}' (ID: ${reminder.id})");

    // 1. Enable WakeLock to wake display and prevent timeout while ringing
    try {
      await WakelockPlus.enable();
      debugPrint("AlarmService: WakeLock acquired.");
    } catch (e) {
      debugPrint("AlarmService: Failed to acquire WakeLock: $e");
    }

    // 2. Start Audio Playback
    await _startAudio(reminder.ringtone);

    // 3. Start Vibration
    await _startVibration();

    // 4. Start 30-second Ringing Countdown Timer
    _startCountdownTimer();

    // 5. Push AlarmScreen to globalNavigatorKey for immediate display
    if (globalNavigatorKey.currentState != null) {
      debugPrint("AlarmService: Pushing AlarmScreen to globalNavigatorKey for '${reminder.title}'");
      globalNavigatorKey.currentState?.push(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => AlarmScreen(reminder: reminder),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      );
    } else {
      debugPrint("AlarmService ERROR: globalNavigatorKey.currentState is NULL!");
    }
  }

  /// Handles user answering the reminder.
  Future<void> answer() async {
    debugPrint("AlarmService: Alarm answered.");
    await stopAlarm();
  }

  /// Handles user declining the reminder.
  Future<void> decline() async {
    debugPrint("AlarmService: Alarm declined.");
    await stopAlarm();
  }

  /// Handles user snoozing the reminder for 5 minutes.
  Future<void> snooze() async {
    final activeReminder = currentSession.value?.reminder;
    if (activeReminder != null) {
      debugPrint(
          "AlarmService: Snoozing alarm '${activeReminder.title}' for 5 minutes.");
      final snoozeDate = DateTime.now().add(const Duration(minutes: 5));
      final snoozeId = 'snooze_${activeReminder.id}';

      final snoozeReminder = ReminderData(
        id: snoozeId,
        title: 'Snoozed: ${activeReminder.title}',
        description: activeReminder.description,
        date: snoozeDate,
        time: TimeOfDay.fromDateTime(snoozeDate),
        repeat: RepeatOption.never,
        category: activeReminder.category,
        voiceReminder: false,
        ringtone: activeReminder.ringtone,
        notes: activeReminder.notes,
      );

      await ReminderRepository.instance.add(snoozeReminder);
    }
    await stopAlarm();
  }

  /// Completely stops the alarm session and releases all resources.
  ///
  /// Guarantees:
  /// - WakeLock is released immediately
  /// - Audio player stops immediately
  /// - Vibration is cancelled immediately
  /// - Timer is cancelled immediately
  /// - `currentSession` notifier is reset to null
  Future<void> stopAlarm() async {
    _timer?.cancel();
    _timer = null;

    // 1. Stop Native Foreground Service & Native Vibration immediately
    try {
      await NativeAlarmService.instance.stopNativeService();
    } catch (e) {
      debugPrint("AlarmService: Error stopping native service: $e");
    }

    // 2. Stop Flutter Vibration
    try {
      await Vibration.cancel();
      debugPrint("AlarmService: Flutter vibration cancelled.");
    } catch (e) {
      debugPrint("AlarmService: Error cancelling vibration: $e");
    }

    // 3. Stop Audio
    try {
      await _audioPlayer.stop();
    } catch (e) {
      debugPrint("AlarmService: Error stopping AudioPlayer: $e");
    }

    // 4. Release WakeLock
    try {
      await WakelockPlus.disable();
      debugPrint("AlarmService: WakeLock released.");
    } catch (e) {
      debugPrint("AlarmService: Error releasing WakeLock: $e");
    }

    // 5. Hide Native Overlay Window if showing
    try {
      await OverlayService.instance.hideOverlay();
    } catch (e) {
      debugPrint("AlarmService: Error hiding overlay: $e");
    }

    _isRinging = false;
    currentSession.value = null;

    if (globalNavigatorKey.currentState != null && globalNavigatorKey.currentState!.canPop()) {
      debugPrint("AlarmService: Popping AlarmScreen from globalNavigatorKey...");
      globalNavigatorKey.currentState?.pop();
    }

    debugPrint("AlarmService: Alarm session ended cleanly.");
  }

  // ── Internal Helpers ──────────────────────────────────────────────────

  Future<void> _startAudio(String ringtone) async {
    try {
      await _audioPlayer.setLoopMode(LoopMode.one);

      if (ringtone.contains('/') || ringtone.contains('\\')) {
        // Custom device ringtone path
        final file = File(ringtone);
        if (file.existsSync()) {
          await _audioPlayer.setFilePath(ringtone);
        } else {
          debugPrint(
              "AlarmService WARNING: Custom ringtone file not found at '$ringtone'. Falling back to default asset.");
          await _audioPlayer.setAsset('assets/audio/default.mp3');
        }
      } else {
        // Preset asset ringtone
        final formattedName = ringtone.toLowerCase().replaceAll(' ', '_');
        final assetPath = 'assets/audio/$formattedName.mp3';
        try {
          await _audioPlayer.setAsset(assetPath);
        } catch (_) {
          debugPrint(
              "AlarmService WARNING: Preset asset '$assetPath' missing. Falling back to default.mp3");
          await _audioPlayer.setAsset('assets/audio/default.mp3');
        }
      }

      await _audioPlayer.play();
      debugPrint("AlarmService: Playing ringtone '$ringtone'");
    } catch (e) {
      debugPrint(
          "AlarmService ERROR: Audio playback failed for ringtone '$ringtone': $e");
    }
  }

  Future<void> _startVibration() async {
    // Vibration is managed natively by AlarmForegroundService to ensure a single unified vibration session.
    debugPrint("AlarmService: Vibration active via native AlarmForegroundService.");
  }

  void _startCountdownTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final session = currentSession.value;
      if (session == null || !_isRinging) {
        timer.cancel();
        return;
      }

      final nextSeconds = session.secondsLeft - 1;
      if (nextSeconds > 0) {
        currentSession.value = session.copyWith(secondsLeft: nextSeconds);
      } else {
        debugPrint("AlarmService: 30-second ringing timeout reached.");
        timer.cancel();
        decline(); // Automatically decline on 30s timeout
      }
    });
  }
}
