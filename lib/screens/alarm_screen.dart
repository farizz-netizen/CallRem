import 'dart:ui';
import 'package:flutter/material.dart';

import '../models/reminder_data.dart';
import '../services/alarm_service.dart';
import '../theme/app_design.dart';

/// Presentation-only incoming alarm call screen matching reference design.
///
/// Automatically toggles between Slide-to-Answer (Locked state)
/// and Accept/Decline buttons (Unlocked state) based on [AlarmSession.isLocked].
class AlarmScreen extends StatefulWidget {
  const AlarmScreen({super.key, this.reminder});

  /// Optional reminder fallback for direct preview/navigation testing.
  final ReminderData? reminder;

  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen>
    with TickerProviderStateMixin {
  late AnimationController _slideController;
  late Animation<double> _slideAnimation;

  @override
  void initState() {
    super.initState();
    debugPrint("====> AlarmScreen: initState() CALLED");

    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _slideAnimation = CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutQuart,
    );
    _slideController.forward();

    AlarmService.instance.currentSession.addListener(_onSessionChanged);
    if (AlarmService.instance.currentSession.value != null) {
      _wasActive = true;
    }
  }

  bool _wasActive = false;

  void _onSessionChanged() {
    final session = AlarmService.instance.currentSession.value;
    if (session != null) {
      _wasActive = true;
    } else if (_wasActive && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    AlarmService.instance.currentSession.removeListener(_onSessionChanged);
    _slideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AlarmSession?>(
      valueListenable: AlarmService.instance.currentSession,
      builder: (context, session, _) {
        final reminder = session?.reminder ?? widget.reminder;
        final isLocked = session?.isLocked ?? false;

        if (reminder == null) {
          return const Scaffold(
            backgroundColor: AppDesign.background,
            body: SizedBox.expand(),
          );
        }

        final secondsLeft = session?.secondsLeft ?? 30;

        return Scaffold(
          backgroundColor: AppDesign.background,
          body: Stack(
            children: [
              // ── Top Purple Radial Ambient Glow ──
              Positioned.fill(
                child: Container(
                  decoration: const BoxDecoration(
                    color: AppDesign.background,
                    gradient: RadialGradient(
                      center: Alignment(0, -0.7),
                      radius: 1.1,
                      colors: [
                        Color(0xFF4A148C), // Deep Purple
                        Color(0xFF1E0038),
                        AppDesign.background,
                      ],
                      stops: [0.0, 0.5, 1.0],
                    ),
                  ),
                ),
              ),

              Positioned.fill(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.25),
                  ),
                ),
              ),

              // ── Foreground Call UI ──
              SafeArea(
                child: Column(
                  children: [
                    const SizedBox(height: AppDesign.spaceXl * 1.2),

                    // Top Call Type Indicator
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          "mobile • CallRem",
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppDesign.spaceSm),

                    // Contact Name / Title
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppDesign.spaceLg),
                      child: Text(
                        reminder.title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 38,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),

                    if (reminder.description.isNotEmpty) ...[
                      const SizedBox(height: AppDesign.spaceXs),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppDesign.spaceLg),
                        child: Text(
                          reminder.description,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],

                    const Spacer(),

                    // Ringing Seconds Left
                    Text(
                      "Ringing... 0:${secondsLeft.toString().padLeft(2, '0')}",
                      style: const TextStyle(
                        color: AppDesign.accentLight,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppDesign.spaceLg),

                    // ── Upper Action Row ("Remind Me" & "Message") ──
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppDesign.spaceXl * 1.5),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildSmallActionButton(
                            icon: Icons.alarm,
                            label: "Remind Me",
                            onTap: () => AlarmService.instance.snooze(),
                          ),
                          _buildSmallActionButton(
                            icon: Icons.chat_bubble,
                            label: "Message",
                            onTap: () {},
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppDesign.spaceXl * 1.5),

                    // ── Bottom Call Controls (Locked vs Unlocked) ──
                    AnimatedBuilder(
                      animation: _slideAnimation,
                      builder: (context, child) {
                        return Transform.translate(
                          offset: Offset(0, 80 * (1 - _slideAnimation.value)),
                          child: Opacity(
                            opacity: _slideAnimation.value,
                            child: child,
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppDesign.spaceXl,
                          vertical: AppDesign.spaceLg,
                        ),
                        child: isLocked
                            ? _buildLockedCallControls()
                            : _buildUnlockedCallControls(),
                      ),
                    ),

                    const SizedBox(height: AppDesign.spaceLg),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Action Row Button ("Remind Me" / "Message")
  Widget _buildSmallActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 22),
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

  /// Unlocked State: Accept & Decline Circular Buttons
  Widget _buildUnlockedCallControls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildCircleButton(
          icon: Icons.call_end,
          label: "Decline",
          color: const Color(0xFFFF3B30),
          onTap: () => AlarmService.instance.decline(),
        ),
        _buildCircleButton(
          icon: Icons.call,
          label: "Accept",
          color: const Color(0xFF34C759),
          onTap: () => AlarmService.instance.answer(),
        ),
      ],
    );
  }

  /// Locked State: Decline Button + Slide-to-Answer Control
  Widget _buildLockedCallControls() {
    return Row(
      children: [
        _buildCircleButton(
          icon: Icons.call_end,
          label: "Decline",
          color: const Color(0xFFFF3B30),
          onTap: () => AlarmService.instance.decline(),
        ),
        const SizedBox(width: AppDesign.spaceLg),
        Expanded(
          child: _SlideToAnswerControl(
            onAnswer: () => AlarmService.instance.answer(),
          ),
        ),
      ],
    );
  }

  Widget _buildCircleButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.4),
                  blurRadius: 18,
                  spreadRadius: 2,
                )
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 32),
          ),
        ),
        const SizedBox(height: AppDesign.spaceSm),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

/// Custom Slide-to-Answer Widget matching iPhone call UI reference image.
class _SlideToAnswerControl extends StatefulWidget {
  const _SlideToAnswerControl({required this.onAnswer});

  final VoidCallback onAnswer;

  @override
  State<_SlideToAnswerControl> createState() => _SlideToAnswerControlState();
}

class _SlideToAnswerControlState extends State<_SlideToAnswerControl> {
  double _dragPosition = 0.0;
  bool _submitted = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxDrag = constraints.maxWidth - 60.0; // 60 is handle width
        return Container(
          height: 64,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.1),
              width: 1,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(left: 40),
                  child: Text(
                    "slide to answer",
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.55),
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: _dragPosition,
                top: 2,
                bottom: 2,
                child: GestureDetector(
                  onHorizontalDragUpdate: (details) {
                    if (_submitted) return;
                    setState(() {
                      _dragPosition = (_dragPosition + details.delta.dx)
                          .clamp(0.0, maxDrag);
                    });
                  },
                  onHorizontalDragEnd: (details) {
                    if (_submitted) return;
                    if (_dragPosition >= maxDrag * 0.7) {
                      setState(() {
                        _dragPosition = maxDrag;
                        _submitted = true;
                      });
                      widget.onAnswer();
                    } else {
                      setState(() {
                        _dragPosition = 0.0;
                      });
                    }
                  },
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 8,
                          spreadRadius: 1,
                        )
                      ],
                    ),
                    child: const Icon(
                      Icons.call,
                      color: Color(0xFF34C759),
                      size: 28,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
