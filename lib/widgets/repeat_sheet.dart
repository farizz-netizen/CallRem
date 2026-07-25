import 'package:flutter/material.dart';

import '../models/repeat_option.dart';
import '../theme/app_design.dart';

/// A modal bottom sheet for selecting a [RepeatOption].
///
/// Shows a radio-style list of all repeat frequencies with a
/// "Done" button at the bottom.
class RepeatSheet extends StatefulWidget {
  const RepeatSheet._({required this.current});

  /// The currently selected repeat option.
  final RepeatOption current;

  /// Shows the repeat selection sheet and returns the chosen option,
  /// or `null` if dismissed.
  static Future<RepeatOption?> show(
    BuildContext context,
    RepeatOption current,
  ) {
    return showModalBottomSheet<RepeatOption>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => RepeatSheet._(current: current),
    );
  }

  @override
  State<RepeatSheet> createState() => _RepeatSheetState();
}

class _RepeatSheetState extends State<RepeatSheet> {
  late RepeatOption _selected;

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
                'Repeat',
                style: TextStyle(
                  color: AppDesign.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppDesign.spaceMd),

              // ── Options ──
              ...RepeatOption.values.map((option) {
                final isSelected = option == _selected;
                return InkWell(
                  onTap: () => setState(() => _selected = option),
                  borderRadius: BorderRadius.circular(AppDesign.radiusSm),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppDesign.spaceSm + 4,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            option.label,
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
                              ? const Icon(
                                  Icons.check,
                                  color: Colors.white,
                                  size: 14,
                                )
                              : null,
                        ),
                      ],
                    ),
                  ),
                );
              }),

              const SizedBox(height: AppDesign.spaceLg),

              // ── Done button ──
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(_selected),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppDesign.accent,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(AppDesign.radiusFull),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Done'),
                ),
              ),
              const SizedBox(height: AppDesign.spaceSm),
            ],
          ),
        ),
      ),
    );
  }
}
