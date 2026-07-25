import 'package:flutter/material.dart';

import '../models/reminder_category.dart';
import '../theme/app_design.dart';

/// A modal bottom sheet for selecting a [ReminderCategory].
///
/// Shows a radio-style list of all categories with coloured icons and a
/// "+" button to add a new category (visual-only for now).
class CategorySheet extends StatefulWidget {
  const CategorySheet._({required this.current});

  /// The currently selected category.
  final ReminderCategory current;

  /// Shows the category selection sheet and returns the chosen category,
  /// or `null` if the sheet is dismissed without selection.
  static Future<ReminderCategory?> show(
    BuildContext context,
    ReminderCategory current,
  ) {
    return showModalBottomSheet<ReminderCategory>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => CategorySheet._(current: current),
    );
  }

  @override
  State<CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<CategorySheet> {
  late ReminderCategory _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.current;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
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
              // ── Handle ──
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppDesign.spaceMd),
                  decoration: BoxDecoration(
                    color: AppDesign.onSurfaceMuted,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // ── Title ──
              const Text(
                'Select Category',
                style: TextStyle(
                  color: AppDesign.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppDesign.spaceMd),

              // ── Category list ──
              ...ReminderCategory.values.map((cat) {
                final isSelected = cat == _selected;
                return _buildOption(
                  icon: cat.icon,
                  label: cat.label,
                  color: cat.color,
                  isSelected: isSelected,
                  onTap: () {
                    setState(() => _selected = cat);
                    Navigator.of(context).pop(cat);
                  },
                );
              }),

              const SizedBox(height: AppDesign.spaceMd),

              // ── Add new ──
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.add, color: AppDesign.accent),
                  label: const Text('Add New Category'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppDesign.accent,
                    side: const BorderSide(color: AppDesign.accent),
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(AppDesign.radiusFull),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppDesign.spaceSm),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOption({
    required IconData icon,
    required String label,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDesign.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppDesign.spaceSm + 2),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: AppDesign.spaceSm + 4),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: AppDesign.onSurface,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? AppDesign.accent : Colors.transparent,
                border: Border.all(
                  color: isSelected
                      ? AppDesign.accent
                      : AppDesign.onSurfaceMuted,
                  width: 2,
                ),
              ),
              child: isSelected
                  ? const Icon(Icons.check, color: Colors.white, size: 14)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
