/// Entry point for the CallRem application.
///
/// Initialises Hive storage, registers type adapters, opens the reminder
/// box via [ReminderRepository], then launches [CallRemApp].
library;

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'models/hive_adapters.dart';
import 'screens/alarm_screen.dart';
import 'screens/app_shell.dart';
import 'services/alarm_service.dart';
import 'services/native_alarm_service.dart';
import 'services/notification_service.dart';
import 'services/overlay_service.dart';
import 'services/reminder_repository.dart';
import 'theme/app_design.dart';

/// Global key to enable navigation from background callbacks without BuildContext.
final GlobalKey<NavigatorState> globalNavigatorKey = GlobalKey<NavigatorState>();

/// Application bootstrap.
Future<void> main() async {
  debugPrint("====> [LOG:Dart] main() STARTED");

  // Catch uncaught Flutter framework errors
  FlutterError.onError = (FlutterErrorDetails details) {
    debugPrint("====> [LOG:Dart:EXCEPTION] Uncaught FlutterError: ${details.exception}\nStack:\n${details.stack}");
  };

  // Catch uncaught asynchronous errors
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint("====> [LOG:Dart:EXCEPTION] Uncaught Async Error: $error\nStack:\n$stack");
    return true;
  };

  debugPrint("====> [LOG:Dart] Calling WidgetsFlutterBinding.ensureInitialized()");
  WidgetsFlutterBinding.ensureInitialized();

  // Log first frame render
  WidgetsBinding.instance.addPostFrameCallback((Duration timeStamp) {
    debugPrint("====> [LOG:Dart] FIRST FLUTTER FRAME RENDERED! Timestamp: $timeStamp");
  });

  // ── Hive setup ──────────────────────────────────────────────────────────
  debugPrint("====> [LOG:Dart] Initializing HiveFlutter...");
  await Hive.initFlutter();

  // Register adapters exactly once. Guard against hot-restart double-registration.
  if (!Hive.isAdapterRegistered(0)) {
    Hive.registerAdapter(ReminderDataAdapter());
  }
  if (!Hive.isAdapterRegistered(1)) {
    Hive.registerAdapter(RepeatOptionAdapter());
  }
  if (!Hive.isAdapterRegistered(2)) {
    Hive.registerAdapter(ReminderCategoryAdapter());
  }

  debugPrint("====> [LOG:Dart] Loading ReminderRepository...");
  await ReminderRepository.instance.init();

  debugPrint("====> [LOG:Dart] Initializing NotificationService...");
  await NotificationService.instance.init();

  debugPrint("====> [LOG:Dart] Initializing OverlayService...");
  OverlayService.instance.init();

  debugPrint("====> [LOG:Dart] Touching NativeAlarmService.instance...");
  NativeAlarmService.instance;

  debugPrint("====> [LOG:Dart] Requesting notification permissions...");
  await NotificationService.instance.requestPermissions();

  debugPrint("====> [LOG:Dart] Requesting initial alarm payload from NativeAlarmService...");
  final launchPayload = await NativeAlarmService.instance.getInitialAlarmPayload();
  debugPrint("====> [LOG:Dart] Received initial alarm payload: $launchPayload");
  if (launchPayload != null) {
    String? reminderId;
    bool isLocked = false;
    if (launchPayload is Map) {
      reminderId = launchPayload['reminderId'] as String?;
      isLocked = (launchPayload['isLocked'] as bool?) ?? false;
    } else if (launchPayload is String) {
      reminderId = launchPayload;
    }
    if (reminderId != null && reminderId.isNotEmpty) {
      final initialReminder = ReminderRepository.instance.getReminder(reminderId);
      if (initialReminder != null) {
        debugPrint("====> [LOG:Dart] App launched directly by alarm. Starting alarm for '${initialReminder.title}' (isLocked: $isLocked)");
        AlarmService.instance.startAlarm(initialReminder, isLocked: isLocked);
      }
    }
  }

  debugPrint("====> [LOG:Dart] Executing runApp(const CallRemApp())...");
  runApp(const CallRemApp());
}

/// Root widget that configures theming and dynamically switches between
/// [AlarmScreen] and [AppShell] based on [AlarmService.currentSession].
class CallRemApp extends StatelessWidget {
  /// Creates a [CallRemApp].
  const CallRemApp({super.key});

  @override
  Widget build(BuildContext context) {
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
            return AlarmScreen(reminder: session.reminder);
          }
          return const AppShell();
        },
      ),
    );
  }
}