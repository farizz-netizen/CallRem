import 'package:flutter/material.dart';
import '../services/alarm_service.dart';
import '../services/overlay_service.dart';
import '../theme/app_design.dart';

/// Modal dialog prompting user to grant 'Display over other apps' (SYSTEM_ALERT_WINDOW) permission.
class OverlayPermissionDialog extends StatelessWidget {
  const OverlayPermissionDialog({super.key});

  /// Checks if overlay permission is granted; if not, shows the dialog.
  /// Never shows during an active alarm session.
  static Future<bool> showIfNeeded(BuildContext context) async {
    // Never show overlay dialog during an active alarm call session
    if (AlarmService.instance.isRinging ||
        AlarmService.instance.currentSession.value != null) {
      return false;
    }

    final bool isGranted = await OverlayService.instance.checkPermission();
    if (isGranted) return true;

    if (!context.mounted) return false;

    final bool? result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => const OverlayPermissionDialog(),
    );

    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppDesign.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDesign.radiusLg),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppDesign.spaceLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppDesign.spaceSm),
                  decoration: BoxDecoration(
                    color: AppDesign.accent.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.layers_rounded,
                    color: AppDesign.accent,
                    size: 28,
                  ),
                ),
                const SizedBox(width: AppDesign.spaceMd),
                const Expanded(
                  child: Text(
                    "Display Over Other Apps",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppDesign.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDesign.spaceMd),
            const Text(
              "CallRem requires 'Display over other apps' permission to present incoming call simulation screens over other apps when your phone is unlocked.",
              style: TextStyle(
                fontSize: 14,
                color: AppDesign.onSurfaceDim,
                height: 1.4,
              ),
            ),
            const SizedBox(height: AppDesign.spaceLg),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text(
                    "Not Now",
                    style: TextStyle(color: AppDesign.onSurfaceMuted),
                  ),
                ),
                const SizedBox(width: AppDesign.spaceSm),
                ElevatedButton(
                  onPressed: () async {
                    Navigator.of(context).pop(true);
                    await OverlayService.instance.requestPermission();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppDesign.accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppDesign.radiusSm),
                    ),
                  ),
                  child: const Text("Grant Permission"),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
