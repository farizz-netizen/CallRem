/// Entry point for the CallRem application.
///
/// Startup strategy
/// ─────────────────
/// To guarantee AlarmScreen is the FIRST rendered widget during an alarm launch,
/// [main] calls [getInitialAlarmPayload] BEFORE [runApp].  If a payload is
/// returned (alarm launch), [AlarmService.currentSession] is set synchronously.
/// When [runApp] fires, the [ValueListenableBuilder] in [CallRemApp] sees a
/// non-null session and immediately renders [AlarmScreen] — AppShell / HomePage
/// are never built.
///
/// For normal launches the payload returns null; [runApp] renders [AppShell].
/// All expensive non-alarm initialisation (NotificationService, permissions) is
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

/// Application bootstrap.
Future<void> main() async {
  final sw = Stopwatch()..start();
  debugPrint("====> [LOG:Dart] main() STARTED at ${DateTime.now()}");

  // ── Error handlers ───────────────────────────────────────────────────────
  FlutterError.onError = (FlutterErrorDetails details) {
    debugPrint("====> [LOG:Dart:EXCEPTION] FlutterError: ${details.exception}\n${details.stack}");
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint("====> [LOG:Dart:EXCEPTION] Async Error: $error\n$stack");
    return true;
  };

  debugPrint("====> [LOG:Dart] WidgetsFlutterBinding.ensureInitialized() [t=${sw.elapsedMilliseconds}ms]");
  WidgetsFlutterBinding.ensureInitialized();

  // ── Hive ─────────────────────────────────────────────────────────────────
  debugPrint("====> [LOG:Dart] Hive.initFlutter() [t=${sw.elapsedMilliseconds}ms]");
  await Hive.initFlutter();

  if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(ReminderDataAdapter());
  if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(RepeatOptionAdapter());
  if (!Hive.isAdapterRegistered(2)) Hive.registerAdapter(ReminderCategoryAdapter());

  // ── Repository (needed to look up reminder by ID before runApp) ──────────
  debugPrint("====> [LOG:Dart] ReminderRepository.init() [t=${sw.elapsedMilliseconds}ms]");
  await ReminderRepository.instance.init();
  debugPrint("====> [LOG:Dart] ReminderRepository ready [t=${sw.elapsedMilliseconds}ms]");

  // ── OverlayService (sync) ─────────────────────────────────────────────────
  OverlayService.instance.init();

  // ── PRE-runApp alarm check ────────────────────────────────────────────────
  //
  // This is the critical step: by calling getInitialAlarmPayload() here — before
  // runApp() — we can set AlarmService.currentSession synchronously.  The
  // ValueListenableBuilder in CallRemApp will therefore see a non-null session
  // on its FIRST build and render AlarmScreen directly.
  //
  // How it works:
  //   • For a FRESH engine (first cold start): AlarmActivity.configureFlutterEngine()
  //     ran before main() started. The MethodChannel handler is registered and holds
  //     the reminderId. The await below resolves immediately.
  //
  //   • For a WARM engine (cached from MainApplication): main() ran during warm-up
  //     with no alarm context. This call returns null. Instead, AlarmActivity pushed
  //     "onAlarmTriggered" in configureFlutterEngine(), which NativeAlarmService
  //     handles. Since MethodChannel messages are processed before the next vsync,
  //     currentSession is set before the first frame renders.
  //
  //   • Normal app launch (no alarm): returns null, no session set → AppShell.
  debugPrint("====> [LOG:Dart] Initializing NativeAlarmService + checking alarm payload [t=${sw.elapsedMilliseconds}ms]");
  NativeAlarmService.instance; // registers MethodChannel handler

  try {
    final payload = await NativeAlarmService.instance.getInitialAlarmPayload();
    debugPrint("====> [LOG:Dart] getInitialAlarmPayload returned: $payload [t=${sw.elapsedMilliseconds}ms]");

    if (payload is Map) {
      final String? reminderId = payload['reminderId'] as String?;
      if (reminderId != null && reminderId.isNotEmpty) {
        final ReminderData? reminder = ReminderRepository.instance.getReminder(reminderId);
        if (reminder != null) {
          debugPrint("====> [LOG:Dart] Alarm launch detected for '${reminder.title}' — setting session BEFORE runApp()");
          // Set the session synchronously. runApp() → first build → AlarmScreen.
          AlarmService.instance.setSessionBeforeRunApp(reminder);
        } else {
          debugPrint("====> [LOG:Dart] WARNING: Reminder '$reminderId' not found in repository");
        }
      }
    }
  } catch (e) {
    debugPrint("====> [LOG:Dart] getInitialAlarmPayload error (non-alarm launch): $e");
  }

  debugPrint("====> [LOG:Dart] runApp() [t=${sw.elapsedMilliseconds}ms]");
  runApp(const CallRemApp());

  // ── Deferred init (post-frame, does NOT block first frame) ───────────────
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    final postSw = Stopwatch()..start();
    debugPrint("====> [LOG:Dart] POST-FRAME init starting");

    try {
      await NotificationService.instance.init();
      debugPrint("====> [LOG:Dart] NotificationService ready [t=${postSw.elapsedMilliseconds}ms]");
    } catch (e) {
      debugPrint("====> [LOG:Dart] NotificationService.init() error: $e");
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
    debugPrint("====> [LOG:Dart] CallRemApp.build() — session=${AlarmService.instance.currentSession.value?.reminder.id}");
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