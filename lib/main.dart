/// Entry point for the CallRem application.
///
/// Initialises Hive storage, registers type adapters, opens the reminder
/// box via [ReminderRepository], then launches [CallRemApp].
library;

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
  WidgetsFlutterBinding.ensureInitialized();

  // ── Hive setup ──────────────────────────────────────────────────────────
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

  // Open the box and load saved data before first frame.
  await ReminderRepository.instance.init();

  // Initialise notification plugin and timezone database.
  await NotificationService.instance.init();

  // Initialise native overlay channel handler.
  OverlayService.instance.init();

  // Touch NativeAlarmService instance to register MethodChannel listener.
  NativeAlarmService.instance;

  await NotificationService.instance.requestPermissions();

  // Detect if app was launched directly by an alarm before rendering initial frame.
  final launchPayload = await NativeAlarmService.instance.getInitialAlarmPayload();
  if (launchPayload != null && launchPayload.isNotEmpty) {
    final initialReminder = ReminderRepository.instance.getReminder(launchPayload);
    if (initialReminder != null) {
      debugPrint("main(): App launched directly by alarm. Setting active alarm session BEFORE first frame for '${initialReminder.title}'");
      AlarmService.instance.startAlarm(initialReminder);
    }
  }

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