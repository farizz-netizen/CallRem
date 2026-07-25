import 'dart:ui';
import 'package:flutter/material.dart';

import '../models/reminder_category.dart';
import '../models/reminder_data.dart';
import '../services/alarm_service.dart';
import '../theme/app_design.dart';

/// Presentation-only incoming alarm call screen.
///
/// Binds directly to [AlarmService.instance.currentSession].
class AlarmScreen extends StatefulWidget {
  const AlarmScreen({super.key, this.reminder});

  /// Optional reminder fallback for direct preview/navigation testing.
  final ReminderData? reminder;

  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _slideController;
  late Animation<double> _slideAnimation;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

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
    _pulseController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AlarmSession?>(
      valueListenable: AlarmService.instance.currentSession,
      builder: (context, session, _) {
        final reminder = session?.reminder ?? widget.reminder;

        if (reminder == null) {
          return const Scaffold(
            backgroundColor: AppDesign.background,
            body: SizedBox.expand(),
          );
        }

        final secondsLeft = session?.secondsLeft ?? 30;
        final catColor = reminder.category.color;
        final catIcon = reminder.category.icon;

        return Scaffold(
          backgroundColor: AppDesign.background,
          body: Stack(
            children: [
              // ── Blurred Background & Category Radial Glow ──
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: AppDesign.background,
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.3),
                      radius: 1.2,
                      colors: [
                        catColor.withValues(alpha: 0.25),
                        AppDesign.background.withValues(alpha: 0.95),
                        AppDesign.background,
                      ],
                    ),
                  ),
                ),
              ),

              Positioned.fill(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.2),
                  ),
                ),
              ),

              // ── Foreground Call Interface ──
              SafeArea(
                child: Column(
                  children: [
                    const SizedBox(height: AppDesign.spaceXl * 1.5),

                    // Header Subtitle
                    Text(
                      "INCOMING REMINDER • ${reminder.category.label.toUpperCase()}",
                      style: const TextStyle(
                        color: AppDesign.onSurfaceDim,
                        letterSpacing: 2.5,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppDesign.spaceXl * 1.5),

                    // Concentric Pulsing Avatar
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        AnimatedBuilder(
                          animation: _pulseController,
                          builder: (context, child) {
                            return Container(
                              width: 160 + (_pulseController.value * 45),
                              height: 160 + (_pulseController.value * 45),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: catColor.withValues(
                                  alpha: 0.12 - (_pulseController.value * 0.08),
                                ),
                              ),
                            );
                          },
                        ),
                        AnimatedBuilder(
                          animation: _pulseController,
                          builder: (context, child) {
                            return Container(
                              width: 115 + (_pulseController.value * 25),
                              height: 115 + (_pulseController.value * 25),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: catColor.withValues(
                                  alpha: 0.25 - (_pulseController.value * 0.12),
                                ),
                              ),
                            );
                          },
                        ),
                        Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: catColor,
                            boxShadow: [
                              BoxShadow(
                                color: catColor.withValues(alpha: 0.45),
                                blurRadius: 28,
                                spreadRadius: 6,
                              )
                            ],
                          ),
                          child: Icon(catIcon, color: Colors.white, size: 44),
                        ),
                      ],
                    ),

                    const SizedBox(height: AppDesign.spaceXl * 1.5),

                    // Caller Name (Title) & Description
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppDesign.spaceLg),
                      child: Text(
                        reminder.title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppDesign.onSurface,
                          fontSize: 34,
                          fontWeight: FontWeight.bold,
                          height: 1.2,
                        ),
                      ),
                    ),
                    if (reminder.description.isNotEmpty) ...[
                      const SizedBox(height: AppDesign.spaceMd),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppDesign.spaceLg),
                        child: Text(
                          reminder.description,
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppDesign.onSurfaceDim,
                            fontSize: 17,
                          ),
                        ),
                      ),
                    ],

                    const Spacer(),

                    // Countdown Ringing Status
                    Text(
                      "Ringing... 0:${secondsLeft.toString().padLeft(2, '0')}",
                      style: const TextStyle(
                        color: AppDesign.accentLight,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),

                    const SizedBox(height: AppDesign.spaceLg),

                    // Slide-Up Animated Action Controls
                    AnimatedBuilder(
                      animation: _slideAnimation,
                      builder: (context, child) {
                        return Transform.translate(
                          offset: Offset(0, 100 * (1 - _slideAnimation.value)),
                          child: Opacity(
                            opacity: _slideAnimation.value,
                            child: child,
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppDesign.spaceXl,
                          vertical: AppDesign.spaceXl,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildCallButton(
                              icon: Icons.close_rounded,
                              label: "Decline",
                              color: AppDesign.error,
                              onTap: () => AlarmService.instance.decline(),
                            ),
                            _buildCallButton(
                              icon: Icons.snooze_rounded,
                              label: "Snooze",
                              color: AppDesign.onSurfaceDim,
                              onTap: () => AlarmService.instance.snooze(),
                              size: 60,
                            ),
                            _buildCallButton(
                              icon: Icons.call_rounded,
                              label: "Answer",
                              color: AppDesign.success,
                              onTap: () => AlarmService.instance.answer(),
                            ),
                          ],
                        ),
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

  Widget _buildCallButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    double size = 72,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.2),
                  blurRadius: 16,
                  spreadRadius: 2,
                )
              ],
            ),
            child: Icon(icon, color: color, size: size * 0.45),
          ),
        ),
        const SizedBox(height: AppDesign.spaceSm),
        Text(
          label,
          style: TextStyle(
            color: color == AppDesign.onSurfaceDim
                ? AppDesign.onSurfaceDim
                : AppDesign.onSurface,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
