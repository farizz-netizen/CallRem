/// Persistent reminder storage backed by [Hive].
///
/// [ReminderRepository] is the **single source of truth** for all reminder
/// data in the app. It wraps a [Hive] box and exposes a [ValueNotifier] so
/// that any widget can rebuild reactively without an external state-management
/// package.
///
/// Usage:
/// ```dart
/// // 1. Initialise once in main() before runApp():
/// await ReminderRepository.instance.init();
///
/// // 2. Listen in a widget:
/// ValueListenableBuilder<List<ReminderData>>(
///   valueListenable: ReminderRepository.instance.reminders,
///   builder: (context, reminders, _) { ... },
/// );
///
/// // 3. Mutate:
/// await ReminderRepository.instance.add(reminder);
/// await ReminderRepository.instance.delete(id);
/// ```
library;

import 'dart:async';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter/foundation.dart';

import '../models/reminder_data.dart';
import '../models/repeat_option.dart';
import 'notification_service.dart';
import 'voice_service.dart';

/// The Hive box name used to persist reminders.
const _kBoxName = 'reminders';

/// Singleton repository managing [ReminderData] persistence via Hive.
class ReminderRepository {
  ReminderRepository._();

  /// The singleton instance.
  static final ReminderRepository instance = ReminderRepository._();

  late Box<ReminderData> _box;

  /// Live list of all stored reminders, sorted by date then time.
  ///
  /// Widgets should subscribe via [ValueListenableBuilder] to rebuild
  /// automatically when reminders change.
  final ValueNotifier<List<ReminderData>> reminders =
      ValueNotifier(<ReminderData>[]);

  // ── Lifecycle ────────────────────────────────────────────────────────────

  /// Opens the Hive box and populates [reminders].
  ///
  /// Must be called **once** before [runApp].
  Future<void> init() async {
    _box = await Hive.openBox<ReminderData>(_kBoxName);
    await rollForwardRecurring();
    _refresh();
  }

  /// Iterates over all reminders and rolls forward any recurring reminders
  /// whose scheduled time is in the past.
  Future<void> rollForwardRecurring() async {
    bool changed = false;
    final now = DateTime.now();

    for (final reminder in _box.values.toList()) {
      if (reminder.repeat == RepeatOption.never || reminder.repeat == RepeatOption.custom) {
        continue;
      }

      DateTime currentDT = DateTime(
        reminder.date.year,
        reminder.date.month,
        reminder.date.day,
        reminder.time.hour,
        reminder.time.minute,
      );

      if (currentDT.isAfter(now)) {
        continue;
      }

      DateTime nextDate = reminder.date;
      while (currentDT.isBefore(now) || currentDT.isAtSameMomentAs(now)) {
        switch (reminder.repeat) {
          case RepeatOption.daily:
            nextDate = nextDate.add(const Duration(days: 1));
            break;
          case RepeatOption.weekly:
            nextDate = nextDate.add(const Duration(days: 7));
            break;
          case RepeatOption.monthly:
            nextDate = DateTime(nextDate.year, nextDate.month + 1, nextDate.day);
            break;
          case RepeatOption.yearly:
            nextDate = DateTime(nextDate.year + 1, nextDate.month, nextDate.day);
            break;
          default:
            break;
        }
        currentDT = DateTime(
          nextDate.year,
          nextDate.month,
          nextDate.day,
          reminder.time.hour,
          reminder.time.minute,
        );
      }

      final updated = ReminderData(
        id: reminder.id,
        title: reminder.title,
        description: reminder.description,
        date: nextDate,
        time: reminder.time,
        repeat: reminder.repeat,
        category: reminder.category,
        voiceReminder: reminder.voiceReminder,
        ringtone: reminder.ringtone,
        notes: reminder.notes,
        voiceNotePath: reminder.voiceNotePath,
      );

      await _box.put(updated.id, updated);
      unawaited(NotificationService.instance.cancelReminder(updated.id));
      unawaited(NotificationService.instance.scheduleReminder(updated));
      changed = true;
    }

    if (changed) {
      _refresh();
    }
  }

  // ── Queries ──────────────────────────────────────────────────────────────

  /// Returns all reminders whose [ReminderData.date] matches [date]
  /// (year + month + day comparison only).
  List<ReminderData> forDate(DateTime date) {
    return reminders.value.where((r) {
      return r.date.year == date.year &&
          r.date.month == date.month &&
          r.date.day == date.day;
    }).toList();
  }

  /// Returns the stored reminder matching [id], or null if not found.
  ReminderData? getReminder(String id) {
    return _box.get(id);
  }

  // ── Mutations ────────────────────────────────────────────────────────────

  /// Persists a new [reminder].
  ///
  /// Uses [ReminderData.id] as the Hive key so that each reminder is
  /// addressed by its unique identifier.
  Future<void> add(ReminderData reminder) async {
    await _box.put(reminder.id, reminder);
    _refresh();
    // Schedule notification — fire-and-forget; errors are caught inside.
    unawaited(NotificationService.instance.scheduleReminder(reminder));
  }

  /// Replaces the stored reminder that shares [reminder]'s id.
  Future<void> update(ReminderData reminder) async {
    final oldReminder = _box.get(reminder.id);
    if (oldReminder != null &&
        oldReminder.voiceNotePath != null &&
        oldReminder.voiceNotePath != reminder.voiceNotePath) {
      // If voice note was replaced or removed, delete old file
      unawaited(VoiceService.instance.deleteRecording(oldReminder.voiceNotePath!));
    }
    await _box.put(reminder.id, reminder);
    _refresh();
    // Cancel previous and reschedule with new details.
    unawaited(NotificationService.instance.cancelReminder(reminder.id));
    unawaited(NotificationService.instance.scheduleReminder(reminder));
  }

  /// Deletes the reminder with the given [id].
  Future<void> delete(String id) async {
    final reminder = _box.get(id);
    if (reminder != null && reminder.voiceNotePath != null) {
      unawaited(VoiceService.instance.deleteRecording(reminder.voiceNotePath!));
    }
    await _box.delete(id);
    _refresh();
    unawaited(NotificationService.instance.cancelReminder(id));
  }

  // ── Internal ─────────────────────────────────────────────────────────────

  /// Re-reads the box, sorts the list, and notifies listeners.
  void _refresh() {
    final list = _box.values.toList()
      ..sort((a, b) {
        final dateComp = a.date.compareTo(b.date);
        if (dateComp != 0) return dateComp;
        // Secondary sort by time
        final aMinutes = a.time.hour * 60 + a.time.minute;
        final bMinutes = b.time.hour * 60 + b.time.minute;
        return aMinutes.compareTo(bMinutes);
      });
    reminders.value = list;
  }
}
