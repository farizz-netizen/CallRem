import 'package:flutter/material.dart';

import '../theme/app_design.dart';

/// A tappable row used in the Add Reminder form.
///
/// Displays an [icon] and [label] on the left. The right side shows either
/// a [value] text with a chevron, a custom [trailing] widget, or a full
/// [customContent] widget that replaces the label/value layout entirely.
class FormFieldRow extends StatelessWidget {
  /// Creates a [FormFieldRow].
  const FormFieldRow({
    super.key,
    required this.icon,
    required this.label,
    this.value,
    this.onTap,
    this.trailing,
    this.customContent,
  });

  /// Leading icon displayed in a tinted circle.
  final IconData icon;

  /// Primary label text (e.g. "Title", "Date").
  final String label;

  /// Optional value string displayed to the right of the label, with a chevron.
  final String? value;

  /// Callback when the row is tapped.
  final VoidCallback? onTap;

  /// Optional trailing widget that replaces the default value + chevron.
  final Widget? trailing;

  /// Optional widget that replaces the entire label/value area.
  /// Useful for embedding a [TextFormField] directly.
  final Widget? customContent;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      splashColor: AppDesign.accent.withValues(alpha: 0.08),
      highlightColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppDesign.spaceMd,
          horizontal: AppDesign.spaceXs,
        ),
        child: Row(
          children: [
            // ── Icon circle ──
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppDesign.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppDesign.radiusSm),
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: AppDesign.accent, size: 20),
            ),
            const SizedBox(width: AppDesign.spaceSm + 4),

            // ── Content area ──
            Expanded(
              child: customContent != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: const TextStyle(
                            color: AppDesign.onSurfaceDim,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: AppDesign.spaceXs),
                        customContent!,
                      ],
                    )
                  : Text(
                      label,
                      style: const TextStyle(
                        color: AppDesign.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
            ),

            // ── Trailing area ──
            if (trailing != null)
              trailing!
            else if (value != null) ...[
              Text(
                value!,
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
          ],
        ),
      ),
    );
  }
}
