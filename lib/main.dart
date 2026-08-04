/// Entry point for the CallRem application.
///
/// Startup strategy
/// ─────────────────
/// To guarantee AlarmScreen is the FIRST rendered widget during an alarm launch,
/// [main] calls [getInitialAlarmPayload] BEFORE [runApp].  This is always the
/// FRESH engine path: [AlarmActivity.configureFlutterEngine] registers the
/// MethodChannel handler with the alarm payload before Dart starts, so the await
/// below resolves immediately with the reminderId.
///
/// If a payload is returned, [AlarmService.setSessionBeforeRunApp] sets
/// [currentSession] synchronously.  When [runApp] fires, the
/// [ValueListenableBuilder] in [CallRemApp] sees a non-null session and
/// immediately renders [AlarmScreen] — AppShell / HomePage are never built.
///
/// For normal launches (no alarm) the payload returns null; [runApp] renders
/// [AppShell].  All expensive non-alarm initialisation (NotificationService) is
/// deferred to a post-frame callback so it never blocks the first frame.
library;

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'models/hive_adapters.dart';
import 'models/reminder_data.dart';
import 'screens/alarm_screen.dart';
import 'screens/app_shell.dart';
import 'screens/in_call_screen.dart';
import 'services/alarm_service.dart';
import 'services/native_alarm_service.dart';
import 'services/notification_service.dart';
import 'services/overlay_service.dart';
import 'services/reminder_repository.dart';
import 'theme/app_design.dart';

/// Global navigator key — enables navigation from non-widget contexts.
final GlobalKey<NavigatorState> globalNavigatorKey = GlobalKey<NavigatorState>();

/// Global stopwatch started at main() entry — used for timing across the startup.
final Stopwatch mainSw = Stopwatch();

/// Application bootstrap.
Future<void> main() async {
  mainSw.start();
  debugPrint("====> [TIMING] main() STARTED at ${DateTime.now()} epoch=${DateTime.now().millisecondsSinceEpoch}");

  // ── Error handlers ───────────────────────────────────────────────────────
  FlutterError.onError = (FlutterErrorDetails details) {
    debugPrint("====> [LOG:Dart:EXCEPTION] FlutterError: ${details.exception}\n${details.stack}");
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint("====> [LOG:Dart:EXCEPTION] Async Error: $error\n$stack");
    return true;
  };

  debugPrint("====> [TIMING] WidgetsFlutterBinding.ensureInitialized() START [t=${mainSw.elapsedMilliseconds}ms]");
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint("====> [TIMING] WidgetsFlutterBinding.ensureInitialized() DONE [t=${mainSw.elapsedMilliseconds}ms]");

  // ── Hive ─────────────────────────────────────────────────────────────────
  debugPrint("====> [TIMING] Hive.initFlutter() START [t=${mainSw.elapsedMilliseconds}ms]");
  await Hive.initFlutter();
  debugPrint("====> [TIMING] Hive.initFlutter() DONE [t=${mainSw.elapsedMilliseconds}ms]");

  if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(ReminderDataAdapter());
  if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(RepeatOptionAdapter());
  if (!Hive.isAdapterRegistered(2)) Hive.registerAdapter(ReminderCategoryAdapter());

  // ── Repository (needed to look up reminder by ID before runApp) ──────────
  debugPrint("====> [TIMING] ReminderRepository.init() START [t=${mainSw.elapsedMilliseconds}ms]");
  await ReminderRepository.instance.init();
  debugPrint("====> [TIMING] ReminderRepository.init() DONE [t=${mainSw.elapsedMilliseconds}ms]");

  // ── OverlayService (sync) ─────────────────────────────────────────────────
  OverlayService.instance.init();

  // ── PRE-runApp alarm check ──────────────────────────────────────────────
  //
  // Critical: by calling getInitialAlarmPayload() here — before runApp() — we
  // set AlarmService.currentSession synchronously.  CallRemApp's first build
  // sees a non-null session and renders AlarmScreen directly.
  //
  // This always uses the FRESH engine path:
  //   AlarmActivity.configureFlutterEngine() registers the MethodChannel handler
  //   with the alarm reminderId before Dart's main() starts.  The await below
  //   resolves immediately (the handler is already set).  For normal launches
  //   (or alarm launches where the reminderId was not set) it returns null.
  debugPrint("====> [TIMING] NativeAlarmService init + getInitialAlarmPayload START [t=${mainSw.elapsedMilliseconds}ms]");
  NativeAlarmService.instance; // registers MethodChannel handler

  try {
    final payload = await NativeAlarmService.instance.getInitialAlarmPayload();
    debugPrint("====> [TIMING] getInitialAlarmPayload returned: $payload [t=${mainSw.elapsedMilliseconds}ms]");

    if (payload is Map) {
      final String? reminderId = payload['reminderId'] as String?;
      if (reminderId != null && reminderId.isNotEmpty) {
        final ReminderData? reminder = ReminderRepository.instance.getReminder(reminderId);
        if (reminder != null) {
          debugPrint("====> [TIMING] Alarm launch detected '${reminder.title}' — setSessionBeforeRunApp() [t=${mainSw.elapsedMilliseconds}ms]");
          AlarmService.instance.setSessionBeforeRunApp(reminder);
        } else {
          debugPrint("====> [TIMING] WARNING: Reminder '$reminderId' not found in repository");
        }
      }
    }
  } catch (e) {
    debugPrint("====> [TIMING] getInitialAlarmPayload error: $e");
  }

  debugPrint("====> [TIMING] runApp() CALLED [t=${mainSw.elapsedMilliseconds}ms]");
  runApp(const CallRemApp());

  // ── First frame timing ────────────────────────────────────────────────────
  bool _firstFrameLogged = false;
  WidgetsBinding.instance.addTimingsCallback((timings) {
    if (!_firstFrameLogged && timings.isNotEmpty) {
      _firstFrameLogged = true;
      final t = timings.first;
      debugPrint("====> [TIMING] FIRST FRAME rendered: "
          "build=${t.buildDuration.inMilliseconds}ms "
          "raster=${t.rasterDuration.inMilliseconds}ms "
          "total since main()=${mainSw.elapsedMilliseconds}ms");
    }
  });

  // ── Deferred init (post-frame, does NOT block first frame) ───────────────
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    debugPrint("====> [TIMING] POST-FRAME callback [t=${mainSw.elapsedMilliseconds}ms]");
    try {
      await NotificationService.instance.init();
      debugPrint("====> [TIMING] NotificationService.init() DONE [t=${mainSw.elapsedMilliseconds}ms]");
    } catch (e) {
      debugPrint("====> [TIMING] NotificationService.init() error: $e");
    }
  });
}

/// Root widget. Configures theming and switches between [AlarmScreen] and
/// [AppShell] based on [AlarmService.currentSession].
///
/// Because [main] sets [AlarmService.currentSession] before [runApp], the
/// first [build] call already knows whether to show [AlarmScreen] or [AppShell].
/// No routing, no navigation, no flicker.
class CallRemApp extends StatelessWidget {
  const CallRemApp({super.key});

  @override
  Widget build(BuildContext context) {
    debugPrint("====> [TIMING] CallRemApp.build() [t=${mainSw.elapsedMilliseconds}ms] session=${AlarmService.instance.currentSession.value?.reminder.id}");
    return MaterialApp(
      navigatorKey: globalNavigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'CallRem',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppDesign.background,
        colorScheme: const ColorScheme.dark(
          primary: AppDesign.accent,
          surface: AppDesign.surface,
          onSurface: AppDesign.onSurface,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppDesign.background,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: AppDesign.onSurface,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
          iconTheme: IconThemeData(color: AppDesign.onSurface),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: AppDesign.accent,
          foregroundColor: Colors.white,
          shape: CircleBorder(),
        ),
      ),
      home: ValueListenableBuilder<AlarmSession?>(
        valueListenable: AlarmService.instance.currentSession,
        builder: (context, session, child) {
          if (session != null) {
            if (session.state == AlarmSessionState.inCall) {
              debugPrint("====> [LOG:Dart] ValueListenableBuilder → InCallScreen for '${session.reminder.title}'");
              return InCallScreen(reminder: session.reminder);
            }
            debugPrint("====> [LOG:Dart] ValueListenableBuilder → AlarmScreen for '${session.reminder.title}'");
            return AlarmScreen(reminder: session.reminder);
          }
          debugPrint("====> [LOG:Dart] ValueListenableBuilder → AppShell");
          return const AppShell();
        },
      ),
    );
  }
}
