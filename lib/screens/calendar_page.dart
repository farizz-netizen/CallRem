/// Calendar page screen for the CallRem app.
///
/// Displays a full month calendar grid with date selection and
/// a filtered list of reminders for the chosen date.
library;

import 'package:flutter/material.dart';

import '../models/reminder_data.dart';
import '../services/reminder_repository.dart';
import '../theme/app_design.dart';
import '../widgets/reminder_card.dart';
import 'add_reminder_page.dart';

/// Month name abbreviations for display formatting.
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Full month names for the calendar header.
const _fullMonths = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// Full weekday names for the date detail header.
const _weekdays = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday',
  'Friday', 'Saturday', 'Sunday',
];

/// Day header abbreviations for the calendar grid.
const _dayHeaders = ['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'];

/// The calendar tab showing a month grid and per-day reminder list.
///
/// Users can tap any date cell to view reminders for that day.
/// A floating action button allows quick creation of new reminders.
class CalendarPage extends StatefulWidget {
  /// Creates a [CalendarPage].
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late DateTime _currentMonth;
  late DateTime _selectedDate;
  final DateTime _today = DateTime.now();

  @override
  void initState() {
    super.initState();
    _currentMonth = DateTime(_today.year, _today.month);
    _selectedDate = DateTime(_today.year, _today.month, _today.day);
  }

  /// Reminders for the currently selected date, sourced from [ReminderRepository].
  List<ReminderData> get _filteredReminders =>
      ReminderRepository.instance.forDate(_selectedDate);

  /// Formatted header for the selected date (e.g. "10 Jul, Thursday").
  String get _selectedDateLabel {
    final d = _selectedDate;
    // weekday: 1=Mon .. 7=Sun
    final dayName = _weekdays[d.weekday - 1];
    return '${d.day} ${_months[d.month - 1]}, $dayName';
  }

  /// Navigate to the previous month.
  void _prevMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1);
    });
  }

  /// Navigate to the next month.
  void _nextMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1);
    });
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
    if (result != null) {
      await ReminderRepository.instance.add(result);
      if (mounted) setState(() {});
    }
  }

  // ── Calendar grid helpers ─────────────────────────────────────────────

  /// Build the 6×7 grid of date cells for the current month.
  List<List<DateTime?>> _buildCalendarGrid() {
    final firstDay = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final daysInMonth = DateTime(
      _currentMonth.year,
      _currentMonth.month + 1,
      0,
    ).day;

    // Sunday = 0 start offset
    final startWeekday = firstDay.weekday % 7; // Mon=1..Sun=7 → Sun=0

    final grid = <List<DateTime?>>[];
    var day = 1 - startWeekday;

    for (var week = 0; week < 6; week++) {
      final row = <DateTime?>[];
      for (var col = 0; col < 7; col++) {
        if (day >= 1 && day <= daysInMonth) {
          row.add(DateTime(_currentMonth.year, _currentMonth.month, day));
        } else {
          // Out-of-month days
          final overflow = DateTime(
            _currentMonth.year,
            _currentMonth.month,
            day,
          );
          row.add(overflow);
        }
        day++;
      }
      grid.add(row);
    }
    return grid;
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _isCurrentMonth(DateTime date) =>
      date.month == _currentMonth.month && date.year == _currentMonth.year;

  @override
  Widget build(BuildContext context) {
    final grid = _buildCalendarGrid();
    final filtered = _filteredReminders;

    return Scaffold(
      backgroundColor: AppDesign.background,
      floatingActionButton: FloatingActionButton(
  heroTag: 'calendarFab',
        onPressed: _navigateToAddReminder,
        child: const Icon(Icons.add, size: 28),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Month header ──
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDesign.spaceMd,
                vertical: AppDesign.spaceSm,
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: _prevMonth,
                    child: const Icon(
                      Icons.chevron_left_rounded,
                      color: AppDesign.onSurface,
                    ),
                  ),
                  const SizedBox(width: AppDesign.spaceXs),
                  Text(
                    '${_fullMonths[_currentMonth.month - 1]} ${_currentMonth.year}',
                    style: const TextStyle(
                      color: AppDesign.onSurface,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: AppDesign.spaceXs),
                  GestureDetector(
                    onTap: _nextMonth,
                    child: const Icon(
                      Icons.chevron_right_rounded,
                      color: AppDesign.onSurface,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _currentMonth = DateTime(_today.year, _today.month);
                        _selectedDate = DateTime(
                          _today.year,
                          _today.month,
                          _today.day,
                        );
                      });
                    },
                    icon: const Icon(
                      Icons.calendar_today_outlined,
                      color: AppDesign.onSurface,
                      size: 20,
                    ),
                  ),
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(
                      Icons.more_vert,
                      color: AppDesign.onSurface,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),

            // ── Day headers ──
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDesign.spaceSm,
              ),
              child: Row(
                children: _dayHeaders
                    .map(
                      (d) => Expanded(
                        child: Center(
                          child: Text(
                            d,
                            style: const TextStyle(
                              color: AppDesign.onSurfaceMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),

            const SizedBox(height: AppDesign.spaceXs),

            // ── Calendar grid ──
            ...grid.map(
              (week) => Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDesign.spaceSm,
                  vertical: 2,
                ),
                child: Row(
                  children: week.map((date) {
                    if (date == null) {
                      return const Expanded(child: SizedBox(height: 40));
                    }

                    final isToday = _isSameDay(date, _today);
                    final isSelected = _isSameDay(date, _selectedDate);
                    final inMonth = _isCurrentMonth(date);

                    return Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedDate = date),
                        child: Container(
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isToday
                                ? AppDesign.accent
                                : Colors.transparent,
                            shape: BoxShape.circle,
                            border: (isSelected && !isToday)
                                ? Border.all(color: AppDesign.accent, width: 1.5)
                                : null,
                          ),
                          child: Text(
                            '${date.day}',
                            style: TextStyle(
                              color: isToday
                                  ? Colors.white
                                  : inMonth
                                      ? AppDesign.onSurface
                                      : AppDesign.onSurfaceMuted
                                          .withValues(alpha: 0.4),
                              fontSize: 14,
                              fontWeight:
                                  (isToday || isSelected)
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            const SizedBox(height: AppDesign.spaceMd + 4),

            // ── Selected date header ──
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDesign.spaceMd,
              ),
              child: Text(
                _selectedDateLabel,
                style: const TextStyle(
                  color: AppDesign.accent,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            const SizedBox(height: AppDesign.radiusSm),

            // ── Reminders for selected date ──
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.event_busy_outlined,
                            color: AppDesign.onSurfaceMuted.withValues(
                              alpha: 0.5,
                            ),
                            size: 48,
                          ),
                          const SizedBox(height: AppDesign.spaceSm),
                          const Text(
                            'No reminders for this day',
                            style: TextStyle(
                              color: AppDesign.onSurfaceDim,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDesign.spaceMd,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        return Padding(
                          padding: const EdgeInsets.only(
                            bottom: AppDesign.spaceSm,
                          ),
                          child: ReminderCard(reminder: filtered[index]),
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
