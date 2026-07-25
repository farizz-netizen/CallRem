import 'package:flutter/material.dart';

import '../theme/app_design.dart';

/// A horizontal strip showing the current week (SUN–SAT).
///
/// Highlights [selectedDate] with a purple circle. Tapping a date
/// invokes [onDateSelected].
class WeekStrip extends StatelessWidget {
  /// Creates a [WeekStrip].
  const WeekStrip({
    super.key,
    required this.selectedDate,
    required this.onDateSelected,
  });

  /// The currently selected date.
  final DateTime selectedDate;

  /// Callback when a date cell is tapped.
  final ValueChanged<DateTime> onDateSelected;

  @override
  Widget build(BuildContext context) {
    // Calculate the start of the week (Sunday).
    final now = DateTime.now();
    final weekday = now.weekday % 7; // Sunday = 0
    final startOfWeek = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: weekday));

    const dayLabels = ['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'];

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDesign.spaceMd,
        vertical: AppDesign.spaceSm,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(7, (index) {
          final date = startOfWeek.add(Duration(days: index));
          final isSelected = date.year == selectedDate.year &&
              date.month == selectedDate.month &&
              date.day == selectedDate.day;
          final isToday = date.year == now.year &&
              date.month == now.month &&
              date.day == now.day;

          return Expanded(
            child: GestureDetector(
              onTap: () => onDateSelected(date),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    dayLabels[index],
                    style: TextStyle(
                      color: isSelected
                          ? AppDesign.accent
                          : AppDesign.onSurfaceDim,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: AppDesign.spaceSm),
                  AnimatedContainer(
                    duration: AppDesign.animFast,
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppDesign.accent
                          : isToday
                              ? AppDesign.accent.withValues(alpha: 0.12)
                              : Colors.transparent,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${date.day}',
                      style: TextStyle(
                        color: isSelected
                            ? Colors.white
                            : AppDesign.onSurface,
                        fontSize: 15,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}
