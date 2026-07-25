import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../theme/app_design.dart';

/// Available ringtone options.
const _ringtones = [
  'Default',
  'Aurora',
  'Calm Bells',
  'Chime',
  'Digital Tone',
  'Dreamy',
  'Echo',
];

/// A modal bottom sheet for selecting a ringtone.
///
/// Shows a radio-style list of preset ringtones with an
/// "Add from device" option at the bottom.
class RingtoneSheet extends StatefulWidget {
  const RingtoneSheet._({required this.current});

  /// The currently selected ringtone name.
  final String current;

  /// Shows the ringtone selection sheet and returns the chosen ringtone
  /// name, or `null` if dismissed.
  static Future<String?> show(BuildContext context, String current) {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => RingtoneSheet._(current: current),
    );
  }

  @override
  State<RingtoneSheet> createState() => _RingtoneSheetState();
}

class _RingtoneSheetState extends State<RingtoneSheet> {
  late String _selected;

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
                  margin: const EdgeInsets.only(bottom: AppDesign.spaceSm),
                  decoration: BoxDecoration(
                    color: AppDesign.onSurfaceMuted,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // ── Header ──
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back,
                      color: AppDesign.onSurface,
                      size: 22,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: AppDesign.spaceSm),
                  const Text(
                    'Ringtone',
                    style: TextStyle(
                      color: AppDesign.onSurface,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppDesign.spaceMd),

              // ── Ringtone options ──
              ..._ringtones.map((tone) {
                final isSelected = tone == _selected;
                return InkWell(
                  onTap: () {
                    setState(() => _selected = tone);
                    Navigator.of(context).pop(tone);
                  },
                  borderRadius: BorderRadius.circular(AppDesign.radiusSm),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppDesign.spaceSm + 4,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            tone,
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

              const Divider(color: AppDesign.divider, height: AppDesign.spaceLg),

              // ── Add from device ──
              Center(
                child: TextButton.icon(
                  onPressed: () async {
                    final result = await FilePicker.platform.pickFiles(
                      type: FileType.audio,
                    );
                    if (result != null && result.files.single.path != null) {
                      final path = result.files.single.path!;
                      final file = File(path);
                      final ext = path.toLowerCase();
                      final isValidAudio = file.existsSync() &&
                          (ext.endsWith('.mp3') ||
                              ext.endsWith('.wav') ||
                              ext.endsWith('.ogg') ||
                              ext.endsWith('.m4a'));

                      if (!isValidAudio) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'Invalid audio file. Please select a valid MP3, WAV, OGG, or M4A file.'),
                              backgroundColor: AppDesign.error,
                            ),
                          );
                        }
                        return;
                      }

                      setState(() => _selected = path);
                      if (context.mounted) {
                        Navigator.of(context).pop(path);
                      }
                    }
                  },
                  icon: const Icon(Icons.add, color: AppDesign.accent, size: 20),
                  label: const Text(
                    'Add from device',
                    style: TextStyle(
                      color: AppDesign.accent,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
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
}
