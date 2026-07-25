import 'package:flutter/material.dart';

/// Predefined categories for organizing reminders.
enum ReminderCategory { personal, work, home, health, education, other }

/// Extension to provide user-facing labels, icons, and colors for
/// [ReminderCategory].
extension ReminderCategoryExt on ReminderCategory {
  String get label => switch (this) {
    ReminderCategory.personal => 'Personal',
    ReminderCategory.work => 'Work',
    ReminderCategory.home => 'Home',
    ReminderCategory.health => 'Health',
    ReminderCategory.education => 'Education',
    ReminderCategory.other => 'Other',
  };

  IconData get icon => switch (this) {
    ReminderCategory.personal => Icons.person_rounded,
    ReminderCategory.work => Icons.work_rounded,
    ReminderCategory.home => Icons.home_rounded,
    ReminderCategory.health => Icons.favorite_rounded,
    ReminderCategory.education => Icons.school_rounded,
    ReminderCategory.other => Icons.more_horiz_rounded,
  };

  Color get color => switch (this) {
    ReminderCategory.personal => const Color(0xFF7C4DFF),
    ReminderCategory.work => const Color(0xFF448AFF),
    ReminderCategory.home => const Color(0xFF69F0AE),
    ReminderCategory.health => const Color(0xFFFF5252),
    ReminderCategory.education => const Color(0xFFFFAB40),
    ReminderCategory.other => const Color(0xFF90A4AE),
  };
}
