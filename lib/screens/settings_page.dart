/// Settings page for the CallRem app.
///
/// Provides user preferences for notifications, appearance,
/// reminder defaults, sounds, and general app information.
library;

import 'package:flutter/material.dart';

import '../services/overlay_service.dart';
import '../theme/app_design.dart';
import '../widgets/animated_section.dart';

/// The Settings tab providing application preferences.
///
/// Organised into visual sections: Notifications, Appearance,
/// Reminder Defaults, Sounds, and About. Uses toggle switches and
/// tappable rows styled consistently with the rest of the app.
class SettingsPage extends StatefulWidget {
  /// Creates a [SettingsPage].
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  // ── State ──────────────────────────────────────────────────────────────
  bool _pushNotifications = true;
  bool _reminderSound = true;
  bool _vibration = true;
  bool _dailySummary = false;
  bool _darkMode = true;
  bool _voiceByDefault = false;
  int _snoozeMinutes = 5;
  int _defaultLeadMinutes = 15;
  bool _hasOverlayPermission = false;

  @override
  void initState() {
    super.initState();
    _checkOverlayPermission();
  }

  Future<void> _checkOverlayPermission() async {
    final granted = await OverlayService.instance.checkPermission();
    if (mounted) {
      setState(() => _hasOverlayPermission = granted);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesign.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: AppDesign.spaceMd),
          children: [
            // ── Header ──
            const Padding(
              padding: EdgeInsets.only(
                top: AppDesign.spaceMd,
                bottom: AppDesign.spaceLg,
              ),
              child: Text(
                'Settings',
                style: TextStyle(
                  color: AppDesign.onSurface,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            // ── Profile card ──
            AnimatedSection(
              delay: 0,
              child: _buildProfileCard(),
            ),
            const SizedBox(height: AppDesign.spaceLg),

            // ── Notifications ──
            AnimatedSection(
              delay: 1,
              child: _buildSection(
                title: 'Notifications',
                icon: Icons.notifications_outlined,
                children: [
                  _buildToggle(
                    'Push Notifications',
                    'Receive alerts for upcoming reminders',
                    _pushNotifications,
                    (v) => setState(() => _pushNotifications = v),
                  ),
                  _buildToggle(
                    'Reminder Sound',
                    'Play a sound when a reminder triggers',
                    _reminderSound,
                    (v) => setState(() => _reminderSound = v),
                  ),
                  _buildToggle(
                    'Vibration',
                    'Vibrate when a reminder triggers',
                    _vibration,
                    (v) => setState(() => _vibration = v),
                  ),
                  _buildToggle(
                    'Daily Summary',
                    "Get a morning summary of today's reminders",
                    _dailySummary,
                    (v) => setState(() => _dailySummary = v),
                  ),
                  _buildNavRow(
                    'Display Over Other Apps',
                    value: _hasOverlayPermission ? 'Granted' : 'Grant Permission',
                    onTap: () async {
                      await OverlayService.instance.requestPermission();
                      _checkOverlayPermission();
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDesign.spaceMd),

            // ── Appearance ──
            AnimatedSection(
              delay: 2,
              child: _buildSection(
                title: 'Appearance',
                icon: Icons.palette_outlined,
                children: [
                  _buildToggle(
                    'Dark Mode',
                    'Use a dark colour scheme',
                    _darkMode,
                    (v) => setState(() => _darkMode = v),
                  ),
                  _buildNavRow(
                    'Accent Colour',
                    trailing: Container(
                      width: 24,
                      height: 24,
                      decoration: const BoxDecoration(
                        color: AppDesign.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDesign.spaceMd),

            // ── Reminder Defaults ──
            AnimatedSection(
              delay: 3,
              child: _buildSection(
                title: 'Reminder Defaults',
                icon: Icons.tune_rounded,
                children: [
                  _buildNavRow(
                    'Default Snooze',
                    value: '$_snoozeMinutes min',
                    onTap: () => _pickSnooze(),
                  ),
                  _buildNavRow(
                    'Default Lead Time',
                    value: '$_defaultLeadMinutes min before',
                    onTap: () => _pickLeadTime(),
                  ),
                  _buildToggle(
                    'Voice Reminder by Default',
                    'Enable voice alerts on new reminders',
                    _voiceByDefault,
                    (v) => setState(() => _voiceByDefault = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDesign.spaceMd),

            // ── Sounds ──
            AnimatedSection(
              delay: 4,
              child: _buildSection(
                title: 'Sounds',
                icon: Icons.music_note_rounded,
                children: [
                  _buildNavRow(
                    'Default Ringtone',
                    value: 'Default',
                  ),
                  _buildNavRow(
                    'Notification Sound',
                    value: 'Chime',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDesign.spaceMd),

            // ── About ──
            AnimatedSection(
              delay: 5,
              child: _buildSection(
                title: 'About',
                icon: Icons.info_outline_rounded,
                children: [
                  _buildNavRow('Version', value: '1.0.0'),
                  _buildNavRow('Licences'),
                  _buildNavRow('Privacy Policy'),
                  _buildNavRow('Rate the App'),
                ],
              ),
            ),

            const SizedBox(height: AppDesign.spaceXl),
          ],
        ),
      ),
    );
  }

  // ── Profile card ──────────────────────────────────────────────────────

  Widget _buildProfileCard() {
    return Container(
      padding: const EdgeInsets.all(AppDesign.spaceMd),
      decoration: BoxDecoration(
        color: AppDesign.card,
        borderRadius: BorderRadius.circular(AppDesign.radiusLg),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppDesign.accent.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.person_rounded,
              color: AppDesign.accent,
              size: 28,
            ),
          ),
          const SizedBox(width: AppDesign.spaceSm + 4),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CallRem User',
                  style: TextStyle(
                    color: AppDesign.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Manage your profile',
                  style: TextStyle(
                    color: AppDesign.onSurfaceDim,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppDesign.onSurfaceMuted,
            size: 22,
          ),
        ],
      ),
    );
  }

  // ── Section container ─────────────────────────────────────────────────

  Widget _buildSection({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppDesign.card,
        borderRadius: BorderRadius.circular(AppDesign.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDesign.spaceMd,
              AppDesign.spaceMd,
              AppDesign.spaceMd,
              AppDesign.spaceSm,
            ),
            child: Row(
              children: [
                Icon(icon, color: AppDesign.accent, size: 20),
                const SizedBox(width: AppDesign.spaceSm),
                Text(
                  title,
                  style: const TextStyle(
                    color: AppDesign.accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          // Items
          ...children,
          const SizedBox(height: AppDesign.spaceSm),
        ],
      ),
    );
  }

  // ── Toggle row ────────────────────────────────────────────────────────

  Widget _buildToggle(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDesign.spaceMd,
        vertical: AppDesign.spaceSm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppDesign.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppDesign.onSurfaceDim,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppDesign.spaceSm),
          SizedBox(
            height: 28,
            child: FittedBox(
              child: Switch(
                value: value,
                onChanged: onChanged,
                activeThumbColor: AppDesign.accent,
                activeTrackColor: AppDesign.accent.withValues(alpha: 0.4),
                inactiveThumbColor: AppDesign.onSurfaceMuted,
                inactiveTrackColor:
                    AppDesign.onSurfaceMuted.withValues(alpha: 0.2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Navigation row ────────────────────────────────────────────────────

  Widget _buildNavRow(
    String title, {
    String? value,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap ?? () {},
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDesign.spaceMd,
          vertical: AppDesign.spaceSm + 2,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: AppDesign.onSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (value != null)
              Text(
                value,
                style: const TextStyle(
                  color: AppDesign.onSurfaceDim,
                  fontSize: 13,
                ),
              ),
            if (trailing != null) ...[
              const SizedBox(width: AppDesign.spaceSm),
              trailing,
            ],
            const SizedBox(width: AppDesign.spaceXs),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppDesign.onSurfaceMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  // ── Picker helpers ────────────────────────────────────────────────────

  Future<void> _pickSnooze() async {
    final options = [1, 3, 5, 10, 15, 30];
    final picked = await _showOptionSheet<int>(
      'Snooze Duration',
      options.map((m) => _OptionItem('$m minutes', m)).toList(),
      _snoozeMinutes,
    );
    if (picked != null) setState(() => _snoozeMinutes = picked);
  }

  Future<void> _pickLeadTime() async {
    final options = [5, 10, 15, 30, 60];
    final picked = await _showOptionSheet<int>(
      'Lead Time',
      options
          .map((m) => _OptionItem(
              m < 60 ? '$m minutes before' : '1 hour before', m))
          .toList(),
      _defaultLeadMinutes,
    );
    if (picked != null) setState(() => _defaultLeadMinutes = picked);
  }

  Future<T?> _showOptionSheet<T>(
    String title,
    List<_OptionItem<T>> items,
    T current,
  ) {
    return showModalBottomSheet<T>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: AppDesign.card,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppDesign.radiusXl),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDesign.spaceLg,
              vertical: AppDesign.spaceMd,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin:
                        const EdgeInsets.only(bottom: AppDesign.spaceMd),
                    decoration: BoxDecoration(
                      color: AppDesign.onSurfaceMuted,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  title,
                  style: const TextStyle(
                    color: AppDesign.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppDesign.spaceMd),
                ...items.map((item) {
                  final isSelected = item.value == current;
                  return InkWell(
                    onTap: () => Navigator.of(context).pop(item.value),
                    borderRadius:
                        BorderRadius.circular(AppDesign.radiusSm),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppDesign.spaceSm + 4,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.label,
                              style: TextStyle(
                                color: isSelected
                                    ? AppDesign.onSurface
                                    : AppDesign.onSurfaceDim,
                                fontSize: 15,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isSelected
                                  ? AppDesign.accent
                                  : Colors.transparent,
                              border: Border.all(
                                color: isSelected
                                    ? AppDesign.accent
                                    : AppDesign.onSurfaceMuted,
                                width: 2,
                              ),
                            ),
                            child: isSelected
                                ? const Icon(Icons.check,
                                    color: Colors.white, size: 14)
                                : null,
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: AppDesign.spaceSm),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Internal helper for option sheet items.
class _OptionItem<T> {
  const _OptionItem(this.label, this.value);
  final String label;
  final T value;
}
