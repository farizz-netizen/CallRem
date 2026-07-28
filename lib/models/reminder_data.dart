import 'package:flutter/material.dart';

import 'repeat_option.dart';
import 'reminder_category.dart';

/// Data model representing a reminder created by the user.
class ReminderData {
  final String id;
  final String title;
  final String description;
  final DateTime date;
  final TimeOfDay time;
  final RepeatOption repeat;
  final ReminderCategory category;
  final bool voiceReminder;
  final String? voiceNotePath;
  final String ringtone;
  final String notes;

  const ReminderData({
    required this.id,
    required this.title,
    this.description = '',
    required this.date,
    required this.time,
    this.repeat = RepeatOption.never,
    this.category = ReminderCategory.personal,
    this.voiceReminder = false,
    this.voiceNotePath,
    this.ringtone = 'Default',
    this.notes = '',
  });
}
