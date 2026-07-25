/// Home page screen for the CallRem app.
///
/// Displays the main dashboard with a week strip, time-based greeting,
/// and a scrollable list of today's reminders sourced from [ReminderRepository].
library;

import 'package:flutter/material.dart';

import '../models/reminder_data.dart';
import '../services/reminder_repository.dart';
import '../services/notification_service.dart';
import '../theme/app_design.dart';
import '../widgets/animated_section.dart';
import '../widgets/reminder_card.dart';
import '../widgets/week_strip.dart';
import 'add_reminder_page.dart';

/// The primary home tab of the CallRem application.
///
/// Listens to [ReminderRepository.reminders] and rebuilds whenever the list
/// changes. Filters by [_selectedDate] to show only that day's reminders.
class HomePage extends StatefulWidget {
  /// Creates a [HomePage].
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  DateTime _selectedDate = DateTime.now();

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning 👋';
    if (hour < 17) return 'Good Afternoon 👋';
    return 'Good Evening 👋';
  }

  Future<void> _navigateToAddReminder() async {
    final result = await Navigator.of(context).push<ReminderData>(
      PageRouteBuilder<ReminderData>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const AddReminderPage(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final tween = Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOutCubic));
          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
        transitionDuration: AppDesign.animMedium,
      ),
    );

    // Persist the returned reminder, if any.
    if (result != null) {
    await ReminderRepository.instance.add(result);
    await NotificationService.instance.scheduleReminder(result);
}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesign.background,
     floatingActionButton: FloatingActionButton(
  heroTag: 'homeFab',
  onPressed: _navigateToAddReminder,
  child: const Icon(Icons.add, size: 28),
),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Top bar ──
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDesign.spaceMd,
                vertical: AppDesign.spaceSm,
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: AppDesign.accent,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'C',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppDesign.spaceSm),
                  const Text(
                    'CallRem',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(
                      Icons.notifications_outlined,
                      color: AppDesign.onSurface,
                    ),
                  ),
                ],
              ),
            ),

            // ── Week strip ──
            WeekStrip(
              selectedDate: _selectedDate,
              onDateSelected: (date) => setState(() => _selectedDate = date),
            ),

            const SizedBox(height: AppDesign.spaceLg),

            // ── Greeting + reminder count (reactive) ──
            ValueListenableBuilder<List<ReminderData>>(
              valueListenable: ReminderRepository.instance.reminders,
              builder: (context, allReminders, _) {
                final todayReminders =
                    ReminderRepository.instance.forDate(_selectedDate);

                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDesign.spaceMd,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _greeting,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: AppDesign.spaceXs),
                            Text(
                              'You have ${todayReminders.length} reminder${todayReminders.length == 1 ? '' : 's'} today',
                              style: const TextStyle(
                                color: AppDesign.onSurfaceDim,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppDesign.accent.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          onPressed: () {},
                          icon: const Icon(
                            Icons.filter_list_rounded,
                            color: AppDesign.accent,
                            size: 20,
                          ),
                          padding: EdgeInsets.zero,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: AppDesign.spaceMd + 4),

            // ── "Today" label ──
            const Padding(
              padding:
                  EdgeInsets.symmetric(horizontal: AppDesign.spaceMd),
              child: Text(
                'Today',
                style: TextStyle(
                  color: AppDesign.accent,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            const SizedBox(height: AppDesign.radiusSm),

            // ── Reminder list (reactive) ──
            Expanded(
              child: ValueListenableBuilder<List<ReminderData>>(
                valueListenable: ReminderRepository.instance.reminders,
                builder: (context, value, child) {
                  final reminders =
                      ReminderRepository.instance.forDate(_selectedDate);

                  if (reminders.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.notifications_none_rounded,
                            size: 56,
                            color: AppDesign.onSurfaceMuted
                                .withValues(alpha: 0.4),
                          ),
                          const SizedBox(height: AppDesign.spaceSm),
                          const Text(
                            'No reminders for this day',
                            style: TextStyle(
                              color: AppDesign.onSurfaceDim,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: AppDesign.spaceXs),
                          const Text(
                            'Tap + to add one',
                            style: TextStyle(
                              color: AppDesign.onSurfaceMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDesign.spaceMd,
                    ),
                    itemCount: reminders.length,
                    itemBuilder: (context, index) {
                      return AnimatedSection(
                        delay: index,
                        child: Padding(
                          padding: const EdgeInsets.only(
                            bottom: AppDesign.spaceSm,
                          ),
                          child: ReminderCard(reminder: reminders[index]),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
