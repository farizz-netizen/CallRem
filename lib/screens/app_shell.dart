/// Application shell that hosts the main tab navigation.
///
/// Uses [IndexedStack] to preserve tab state and delegates
/// bottom navigation to the [BottomNavBar] widget.
library;

import 'package:flutter/material.dart';

import '../services/native_alarm_service.dart';
import '../services/reminder_repository.dart';
import '../theme/app_design.dart';
import '../widgets/bottom_nav_bar.dart';
import '../widgets/overlay_permission_dialog.dart';
import 'calendar_page.dart';
import 'categories_page.dart';
import 'home_page.dart';
import 'settings_page.dart';

/// Root shell scaffold managing tab-based navigation.
///
/// Wraps four primary pages ([HomePage], [CalendarPage],
/// [CategoriesPage], [SettingsPage]) in an [IndexedStack] and
/// connects them to a [BottomNavBar].
class AppShell extends StatefulWidget {
  /// Creates an [AppShell].
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Safety net: if this is a warm-engine alarm launch, the MethodChannel
      // "onAlarmTriggered" arrived and set the session before AppShell built.
      // processPendingAlarm() handles any edge case where the reminder wasn't
      // in the repository yet when the payload arrived.
      await NativeAlarmService.instance.processPendingAlarm();

      if (mounted) {
        await OverlayPermissionDialog.showIfNeeded(context);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ReminderRepository.instance.rollForwardRecurring();
    }
  }

  final _pages = const [
    HomePage(),
    CalendarPage(),
    CategoriesPage(),
    SettingsPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesign.background,
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),
      bottomNavigationBar: BottomNavBar(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
      ),
    );
  }
}
