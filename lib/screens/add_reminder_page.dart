/// Add Reminder page for the CallRem app.
///
/// Provides a full-featured form for creating new reminders with
/// staggered entrance animations and dark-themed date/time pickers.
library;

import 'package:flutter/material.dart';

import '../models/reminder_category.dart';
import '../models/reminder_data.dart';
import '../models/repeat_option.dart';
import '../services/overlay_service.dart';
import '../theme/app_design.dart';
import '../widgets/animated_section.dart';
import '../widgets/category_sheet.dart';
import '../widgets/form_field_row.dart';
import '../widgets/overlay_permission_dialog.dart';
import '../widgets/repeat_sheet.dart';
import '../widgets/ringtone_sheet.dart';
import '../widgets/voice_recorder_widget.dart';

/// Month name abbreviations for date formatting.
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// A form screen for creating a new [ReminderData] entry.
///
/// Presents a vertically scrollable list of [FormFieldRow] widgets,
/// each staggered with [AnimatedSection] for a polished entrance.
/// The completed reminder is returned via [Navigator.pop].
class AddReminderPage extends StatefulWidget {
  /// Creates an [AddReminderPage].
  const AddReminderPage({super.key, this.existingReminder});

  /// The existing reminder to edit, or null to create a new one.
  final ReminderData? existingReminder;

  @override
  State<AddReminderPage> createState() => _AddReminderPageState();
}

class _AddReminderPageState extends State<AddReminderPage> {
  final _formKey = GlobalKey<FormState>();

  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  RepeatOption _repeatOption = RepeatOption.never;
  ReminderCategory _category = ReminderCategory.personal;
  bool _voiceReminder = false;
  String? _voiceNotePath;
  String _ringtone = 'Default';

  @override
  void initState() {
    super.initState();
    final existing = widget.existingReminder;
    if (existing != null) {
      _titleCtrl.text = existing.title;
      _descCtrl.text = existing.description;
      _notesCtrl.text = existing.notes;
      _selectedDate = existing.date;
      _selectedTime = existing.time;
      _repeatOption = existing.repeat;
      _category = existing.category;
      _voiceReminder = existing.voiceReminder;
      _voiceNotePath = existing.voiceNotePath;
      _ringtone = existing.ringtone;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  // ── Formatted display values ──────────────────────────────────────────

  String get _formattedDate {
    final d = _selectedDate;
    return '${d.day} ${_months[d.month - 1]}, ${d.year}';
  }

  String _formatTime(TimeOfDay t) {
    final hour = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final minute = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  // ── Picker helpers ────────────────────────────────────────────────────

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
      builder: (context, child) => _darkPickerTheme(child),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      builder: (context, child) => _darkPickerTheme(child),
    );
    if (picked != null) setState(() => _selectedTime = picked);
  }

  Future<void> _pickRepeat() async {
    final picked = await RepeatSheet.show(context, _repeatOption);
    if (picked != null) setState(() => _repeatOption = picked);
  }

  Future<void> _pickCategory() async {
    final picked = await CategorySheet.show(context, _category);
    if (picked != null) setState(() => _category = picked);
  }

  Future<void> _pickRingtone() async {
    final picked = await RingtoneSheet.show(context, _ringtone);
    if (picked != null) setState(() => _ringtone = picked);
  }

  /// Wraps a picker dialog child with a dark theme matching the app.
  Widget _darkPickerTheme(Widget? child) {
    return Theme(
      data: ThemeData.dark().copyWith(
        colorScheme: const ColorScheme.dark(
          primary: AppDesign.accent,
          onPrimary: Colors.white,
          surface: AppDesign.card,
          onSurface: AppDesign.onSurface,
        ),
        dialogTheme: const DialogThemeData(backgroundColor: AppDesign.card),
      ),
      child: child ?? const SizedBox.shrink(),
    );
  }

  // ── Save handler ──────────────────────────────────────────────────────

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    // Check overlay permission before scheduling alarm
    final hasOverlay = await OverlayService.instance.checkPermission();
    if (!hasOverlay && mounted) {
      await OverlayPermissionDialog.showIfNeeded(context);
    }

    if (!mounted) return;

    final existing = widget.existingReminder;
    final title = _titleCtrl.text.trim();
    final description = _descCtrl.text.trim();
    final notes = _notesCtrl.text.trim();

    // Edit mode, skip update if nothing changed
    if (existing != null &&
        existing.title == title &&
        existing.description == description &&
        existing.date == _selectedDate &&
        existing.time == _selectedTime &&
        existing.repeat == _repeatOption &&
        existing.category == _category &&
        existing.voiceReminder == _voiceReminder &&
        existing.voiceNotePath == _voiceNotePath &&
        existing.ringtone == _ringtone &&
        existing.notes == notes) {
      Navigator.of(context).pop();
      return;
    }

    final reminder = ReminderData(
      id: existing?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      description: description,
      date: _selectedDate,
      time: _selectedTime,
      repeat: _repeatOption,
      category: _category,
      voiceReminder: _voiceReminder || (_voiceNotePath != null && _voiceNotePath!.isNotEmpty),
      voiceNotePath: _voiceNotePath,
      ringtone: _ringtone,
      notes: notes,
    );

    Navigator.of(context).pop(reminder);
  }

  // ── Build ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesign.background,
      appBar: AppBar(
        backgroundColor: AppDesign.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back, color: Colors.white),
        ),
        centerTitle: true,
        title: Text(
          widget.existingReminder != null ? 'Edit Reminder' : 'Add Reminder',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppDesign.spaceSm),
            child: GestureDetector(
              onTap: _save,
              child: widget.existingReminder != null
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppDesign.spaceSm, vertical: AppDesign.spaceXs),
                      decoration: BoxDecoration(
                        color: AppDesign.accent,
                        borderRadius: BorderRadius.circular(AppDesign.radiusFull),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'Update',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                    )
                  : Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: AppDesign.accent,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.check,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDesign.spaceMd,
            vertical: AppDesign.spaceSm,
          ),
          child: Column(
            children: [
              // 1 ─ Title
              AnimatedSection(
                delay: 0,
                child: FormFieldRow(
                  icon: Icons.edit_outlined,
                  label: 'Title',
                  customContent: TextFormField(
                    controller: _titleCtrl,
                    style: const TextStyle(
                      color: AppDesign.onSurface,
                      fontSize: 15,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'e.g. Call Mom',
                      hintStyle: TextStyle(color: AppDesign.onSurfaceMuted),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Title is required' : null,
                  ),
                ),
              ),
              _divider(),

              // 2 ─ Description
              AnimatedSection(
                delay: 1,
                child: FormFieldRow(
                  icon: Icons.notes_rounded,
                  label: 'Description (Optional)',
                  customContent: TextFormField(
                    controller: _descCtrl,
                    style: const TextStyle(
                      color: AppDesign.onSurface,
                      fontSize: 15,
                    ),
                    maxLines: null,
                    decoration: const InputDecoration(
                      hintText: 'Add more details...',
                      hintStyle: TextStyle(color: AppDesign.onSurfaceMuted),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),
              _divider(),

              // 3 ─ Date
              AnimatedSection(
                delay: 2,
                child: FormFieldRow(
                  icon: Icons.calendar_today_outlined,
                  label: 'Date',
                  value: _formattedDate,
                  onTap: _pickDate,
                ),
              ),
              _divider(),

              // 4 ─ Time
              AnimatedSection(
                delay: 3,
                child: FormFieldRow(
                  icon: Icons.access_time_rounded,
                  label: 'Time',
                  value: _formatTime(_selectedTime),
                  onTap: _pickTime,
                ),
              ),
              _divider(),

              // 5 ─ Repeat
              AnimatedSection(
                delay: 4,
                child: FormFieldRow(
                  icon: Icons.repeat_rounded,
                  label: 'Repeat',
                  value: _repeatOption.label,
                  onTap: _pickRepeat,
                ),
              ),
              _divider(),

              // 6 ─ Category
              AnimatedSection(
                delay: 5,
                child: FormFieldRow(
                  icon: Icons.grid_view_rounded,
                  label: 'Category',
                  onTap: _pickCategory,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: _category.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppDesign.spaceXs + 2),
                      Text(
                        _category.label,
                        style: const TextStyle(
                          color: AppDesign.onSurfaceDim,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(width: AppDesign.spaceXs),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppDesign.onSurfaceMuted,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              _divider(),

              // 7 ─ Voice Reminder
              AnimatedSection(
                delay: 6,
                child: Column(
                  children: [
                    FormFieldRow(
                      icon: Icons.mic_outlined,
                      label: 'Voice Reminder',
                      value: 'Get a voice alert for this reminder',
                      trailing: Switch(
                        value: _voiceReminder,
                        onChanged: (v) {
                          setState(() {
                            _voiceReminder = v;
                          });
                        },
                        activeThumbColor: AppDesign.accent,
                        activeTrackColor: AppDesign.accent.withValues(alpha: 0.4),
                        inactiveThumbColor: AppDesign.onSurfaceMuted,
                        inactiveTrackColor: AppDesign.card,
                      ),
                    ),
                    if (_voiceReminder || _voiceNotePath != null) ...[
                      const SizedBox(height: AppDesign.spaceSm),
                      VoiceRecorderWidget(
                        initialPath: _voiceNotePath,
                        onChanged: (path) {
                          setState(() {
                            _voiceNotePath = path;
                            if (path != null) _voiceReminder = true;
                          });
                        },
                      ),
                      const SizedBox(height: AppDesign.spaceSm),
                    ],
                  ],
                ),
              ),
              _divider(),

              // 8 ─ Ringtone
              AnimatedSection(
                delay: 7,
                child: FormFieldRow(
                  icon: Icons.notifications_outlined,
                  label: 'Ringtone',
                  value: _ringtone,
                  onTap: _pickRingtone,
                ),
              ),
              _divider(),

              // 9 ─ Notes
              AnimatedSection(
                delay: 8,
                child: FormFieldRow(
                  icon: Icons.sticky_note_2_outlined,
                  label: 'Notes (Optional)',
                  customContent: TextFormField(
                    controller: _notesCtrl,
                    style: const TextStyle(
                      color: AppDesign.onSurface,
                      fontSize: 15,
                    ),
                    maxLines: null,
                    decoration: const InputDecoration(
                      hintText: 'Add any notes here...',
                      hintStyle: TextStyle(color: AppDesign.onSurfaceMuted),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: AppDesign.spaceXl),
            ],
          ),
        ),
      ),
    );
  }

  /// A thin horizontal divider matching the app theme.
  Widget _divider() {
    return const Divider(
      color: AppDesign.divider,
      height: 1,
      thickness: 1,
    );
  }
}
