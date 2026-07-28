import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:vibration/vibration.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../main.dart';
import '../models/reminder_data.dart';
import '../models/repeat_option.dart';
import 'native_alarm_service.dart';
import 'overlay_service.dart';
import 'reminder_repository.dart';
import 'voice_service.dart';

/// Operational state of an active alarm session.
enum AlarmSessionState { ringing, inCall }

/// Active alarm session model representing an ongoing ringing or answered call alarm.
class AlarmSession {
  final ReminderData reminder;
  final int secondsLeft;
  final bool isLocked;
  final AlarmSessionState state;

  const AlarmSession({
    required this.reminder,
    required this.secondsLeft,
    this.isLocked = false,
    this.state = AlarmSessionState.ringing,
  });

  AlarmSession copyWith({
    int? secondsLeft,
    bool? isLocked,
    AlarmSessionState? state,
  }) {
    return AlarmSession(
      reminder: reminder,
      secondsLeft: secondsLeft ?? this.secondsLeft,
      isLocked: isLocked ?? this.isLocked,
      state: state ?? this.state,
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
  String? _activeAlarmId;

  /// Primes [currentSession] synchronously **before** [runApp] is called.
  ///
  /// This is the entry point used by [main] when [getInitialAlarmPayload]
  /// returns a payload before the widget tree is built.  Setting the session
  /// here guarantees that [CallRemApp]'s first [build] call sees a non-null
  /// session and renders [AlarmScreen] immediately.
  ///
  /// Does NOT start the countdown timer or acquire WakeLock — those are handled
  /// by [startAlarm] when the MethodChannel callback arrives (or are already
  /// running via the native [AlarmForegroundService]).
  void setSessionBeforeRunApp(ReminderData reminder) {
    if (_isRinging && _activeAlarmId == reminder.id) {
      debugPrint("AlarmService.setSessionBeforeRunApp: session already primed for ${reminder.id}");
      return;
    }
    debugPrint("AlarmService.setSessionBeforeRunApp: priming session for '${reminder.title}'");
    _activeAlarmId = reminder.id;
    _isRinging = true;
    currentSession.value = AlarmSession(
      reminder: reminder,
      secondsLeft: 30,
    );
  }

  /// Starts an incoming alarm ringing session for [reminder].
  ///
  /// If [setSessionBeforeRunApp] already primed the session for the same reminder,
  /// this method starts the countdown timer and acquires the wakelock without
  /// rebuilding the widget tree.  If an alarm is already ringing for a DIFFERENT
  /// reminder, the existing session is stopped first.
  Future<void> startAlarm(ReminderData reminder, {bool isLocked = false}) async {
    // Prevent duplicate triggers for same active reminder
    if (_isRinging && (_activeAlarmId == reminder.id || currentSession.value?.reminder.id == reminder.id)) {
      debugPrint("AlarmService: Alarm for ${reminder.id} already active — starting timer/wakelock only.");
      // Session already shown — just make sure timer is running.
      if (_timer == null) _startCountdownTimer();
      try { await WakelockPlus.enable(); } catch (_) {}
      return;
    }
    _activeAlarmId = reminder.id;

    // Stop any ongoing alarm session clean first without dismissing Activity
    await stopAlarm(dismissActivity: false);

    _isRinging = true;
    currentSession.value = AlarmSession(
      reminder: reminder,
      secondsLeft: 30,
      isLocked: isLocked,
    );
    debugPrint(
        "AlarmService: Starting alarm session for '${reminder.title}' (ID: ${reminder.id})");

    // 1. Enable WakeLock to wake display and prevent timeout while ringing
    try {
      await WakelockPlus.enable();
      debugPrint("AlarmService: WakeLock acquired.");
    } catch (e) {
      debugPrint("AlarmService: Failed to acquire WakeLock: $e");
    }

    // 2. Audio & Vibration managed natively by AlarmForegroundService.
    debugPrint("AlarmService: Audio & Vibration active via native AlarmForegroundService.");

    // 3. Start 30-second Ringing Countdown Timer
    _startCountdownTimer();

    // 4. Pop any modal dialogs so CallRemApp root switcher renders AlarmScreen cleanly
    if (globalNavigatorKey.currentState != null && globalNavigatorKey.currentState!.canPop()) {
      globalNavigatorKey.currentState?.popUntil((route) => route.isFirst);
    }
  }


  /// Handles user answering the reminder call.
  ///
  /// Transitions the active session state from [AlarmSessionState.ringing] to
  /// [AlarmSessionState.inCall], stopping native ringtone & vibration while
  /// keeping the Activity alive and rendering [InCallScreen].
  Future<void> answer() async {
    debugPrint("AlarmService: Alarm answered.");
    _timer?.cancel();
    _timer = null;

    // Stop native ringtone and vibration immediately
    try {
      await NativeAlarmService.instance.stopNativeService();
    } catch (e) {
      debugPrint("AlarmService: Error stopping native ringtone service: $e");
    }
    try {
      await Vibration.cancel();
    } catch (_) {}

    // Transition session state to inCall (keeps session non-null so AppShell/HomePage never renders)
    if (currentSession.value != null) {
      currentSession.value = currentSession.value!.copyWith(
        state: AlarmSessionState.inCall,
      );
    }
  }

  /// Ends the active call session, stops audio playback, releases wakelock,
  /// and finishes native AlarmActivity to return the user to the previous app.
  Future<void> endCall() async {
    debugPrint("AlarmService: End Call pressed.");
    await stopAlarm(dismissActivity: true);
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
        voiceNotePath: activeReminder.voiceNotePath,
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
  Future<void> stopAlarm({bool dismissActivity = true}) async {
    _timer?.cancel();
    _timer = null;

    // 0. Stop any ongoing voice note playback
    await VoiceService.instance.stopAlarmVoiceNote();

    // 1. Stop Native Foreground Service & Dismiss Native AlarmActivity immediately
    if (dismissActivity) {
      try {
        await NativeAlarmService.instance.dismissAlarmActivity();
      } catch (e) {
        debugPrint("AlarmService: Error dismissing native AlarmActivity: $e");
      }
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
    _activeAlarmId = null;
    currentSession.value = null;

    if (globalNavigatorKey.currentState != null && globalNavigatorKey.currentState!.canPop()) {
      globalNavigatorKey.currentState?.popUntil((route) => route.isFirst);
    }

    debugPrint("AlarmService: Alarm session ended cleanly.");
  }

  // ── Internal Helpers ──────────────────────────────────────────────────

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
