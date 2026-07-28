import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';

import '../models/reminder_category.dart';
import '../models/reminder_data.dart';
import '../services/alarm_service.dart';
import '../services/voice_service.dart';
import '../theme/app_design.dart';

/// Full-screen In-Call UI presented when an incoming alarm call is answered.
///
/// Mimics the native Android/iOS phone in-call interface with:
/// - Contact Avatar & Caller Header
/// - Live Elapsed Call Timer (`00:05`)
/// - Automatic Voice Reminder Playback & Replay/Pause controls
/// - Speaker Toggle
/// - View Notes bottom sheet
/// - Red End Call button
class InCallScreen extends StatefulWidget {
  const InCallScreen({super.key, required this.reminder});

  final ReminderData reminder;

  @override
  State<InCallScreen> createState() => _InCallScreenState();
}

class _InCallScreenState extends State<InCallScreen> {
  int _elapsedSeconds = 0;
  Timer? _callTimer;

  bool _isPlayingVoiceNote = false;
  bool _isSpeakerOn = true;
  bool _isMuted = false;

  @override
  void initState() {
    super.initState();
    _startCallTimer();
    _playVoiceNoteIfNeeded();
  }

  void _startCallTimer() {
    _elapsedSeconds = 0;
    _callTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _elapsedSeconds++;
        });
      }
    });
  }

  String get _formattedCallDuration {
    final mins = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _playVoiceNoteIfNeeded() async {
    final voicePath = widget.reminder.voiceNotePath;
    if (voicePath != null && voicePath.isNotEmpty) {
      if (mounted) setState(() => _isPlayingVoiceNote = true);
      await VoiceService.instance.playAlarmVoiceNote(
        voicePath,
        onComplete: () {
          if (mounted) setState(() => _isPlayingVoiceNote = false);
        },
      );
    }
  }

  Future<void> _handleReplay() async {
    final voicePath = widget.reminder.voiceNotePath;
    if (voicePath != null && voicePath.isNotEmpty) {
      if (mounted) setState(() => _isPlayingVoiceNote = true);
      await VoiceService.instance.playAlarmVoiceNote(
        voicePath,
        onComplete: () {
          if (mounted) setState(() => _isPlayingVoiceNote = false);
        },
      );
    }
  }

  Future<void> _handleTogglePlayPause() async {
    final voicePath = widget.reminder.voiceNotePath;
    if (voicePath == null || voicePath.isEmpty) return;

    if (_isPlayingVoiceNote) {
      await VoiceService.instance.stopAlarmVoiceNote();
      if (mounted) setState(() => _isPlayingVoiceNote = false);
    } else {
      await _handleReplay();
    }
  }

  void _showNotesSheet() {
    final r = widget.reminder;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppDesign.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppDesign.radiusLg)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppDesign.spaceLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.sticky_note_2_outlined, color: AppDesign.accent),
                  const SizedBox(width: AppDesign.spaceSm),
                  Text(
                    'Notes: ${r.title}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppDesign.spaceMd),
              if (r.description.isNotEmpty) ...[
                const Text(
                  'Description',
                  style: TextStyle(
                    color: AppDesign.onSurfaceMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  r.description,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
                const SizedBox(height: AppDesign.spaceMd),
              ],
              if (r.notes.isNotEmpty) ...[
                const Text(
                  'Notes',
                  style: TextStyle(
                    color: AppDesign.onSurfaceMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  r.notes,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ] else if (r.description.isEmpty) ...[
                const Text(
                  'No additional notes provided for this reminder.',
                  style: TextStyle(color: AppDesign.onSurfaceMuted, fontSize: 14),
                ),
              ],
              const SizedBox(height: AppDesign.spaceLg),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Close', style: TextStyle(color: AppDesign.accentLight)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _callTimer?.cancel();
    VoiceService.instance.stopAlarmVoiceNote();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.reminder;
    final initial = r.title.isNotEmpty ? r.title[0].toUpperCase() : 'C';
    final hasVoiceNote = r.voiceNotePath != null && r.voiceNotePath!.isNotEmpty;
    final hasNotes = r.notes.isNotEmpty || r.description.isNotEmpty;

    return Scaffold(
      backgroundColor: AppDesign.background,
      body: Stack(
        children: [
          // Ambient Gradient Background
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.6),
                  radius: 1.2,
                  colors: [
                    r.category.color.withValues(alpha: 0.35),
                    const Color(0xFF1E0038),
                    AppDesign.background,
                  ],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
            ),
          ),

          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 50, sigmaY: 50),
              child: Container(color: Colors.black.withValues(alpha: 0.3)),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: AppDesign.spaceXl * 1.2),

                // Top Call Status Bar
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFF34C759),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      "In Call • $_formattedCallDuration",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),

                const Spacer(flex: 1),

                // Contact Avatar
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    color: r.category.color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: r.category.color.withValues(alpha: 0.4),
                        blurRadius: 24,
                        spreadRadius: 4,
                      )
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initial,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 44,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                const SizedBox(height: AppDesign.spaceMd),

                // Title
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppDesign.spaceXl),
                  child: Text(
                    r.title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                const SizedBox(height: 6),

                // Category & Phone Subtitle
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${r.category.label} • CallRem Voice Alert',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),

                const Spacer(flex: 2),

                // Voice Reminder Status Card
                if (hasVoiceNote) ...[
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: AppDesign.spaceXl),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDesign.spaceMd,
                      vertical: AppDesign.spaceSm,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(AppDesign.radiusLg),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _isPlayingVoiceNote
                              ? Icons.volume_up_rounded
                              : Icons.voice_over_off_rounded,
                          color: _isPlayingVoiceNote
                              ? AppDesign.accentLight
                              : Colors.white70,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _isPlayingVoiceNote
                              ? 'Playing Voice Reminder...'
                              : 'Voice Reminder Finished',
                          style: TextStyle(
                            color: _isPlayingVoiceNote
                                ? AppDesign.accentLight
                                : Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppDesign.spaceLg),
                ],

                // Control Buttons Grid (Speaker, Mute, Replay, Notes)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppDesign.spaceXl * 1.2),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _buildInCallControlButton(
                            icon: _isSpeakerOn ? Icons.volume_up : Icons.volume_down,
                            label: 'Speaker',
                            isActive: _isSpeakerOn,
                            onTap: () => setState(() => _isSpeakerOn = !_isSpeakerOn),
                          ),
                          _buildInCallControlButton(
                            icon: _isMuted ? Icons.mic_off : Icons.mic,
                            label: 'Mute',
                            isActive: _isMuted,
                            onTap: () => setState(() => _isMuted = !_isMuted),
                          ),
                          if (hasVoiceNote)
                            _buildInCallControlButton(
                              icon: _isPlayingVoiceNote
                                  ? Icons.pause_circle_filled_rounded
                                  : Icons.play_circle_fill_rounded,
                              label: _isPlayingVoiceNote ? 'Pause' : 'Play',
                              isActive: _isPlayingVoiceNote,
                              onTap: _handleTogglePlayPause,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppDesign.spaceLg),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          if (hasVoiceNote)
                            _buildInCallControlButton(
                              icon: Icons.replay_rounded,
                              label: 'Replay Note',
                              isActive: false,
                              onTap: _handleReplay,
                            ),
                          if (hasNotes)
                            _buildInCallControlButton(
                              icon: Icons.article_outlined,
                              label: 'View Notes',
                              isActive: false,
                              onTap: _showNotesSheet,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                const Spacer(flex: 1),

                // Large Red End Call Button
                Padding(
                  padding: const EdgeInsets.only(bottom: AppDesign.spaceXl * 1.5),
                  child: GestureDetector(
                    onTap: () => AlarmService.instance.endCall(),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFF3B30),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Color(0x66FF3B30),
                                blurRadius: 20,
                                spreadRadius: 2,
                              )
                            ],
                          ),
                          child: const Icon(
                            Icons.call_end,
                            color: Colors.white,
                            size: 34,
                          ),
                        ),
                        const SizedBox(height: AppDesign.spaceSm),
                        const Text(
                          "End Call",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInCallControlButton({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: isActive
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: isActive ? Colors.black : Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(height: AppDesign.spaceXs + 2),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
