import 'package:flutter/material.dart';

import '../models/reminder_category.dart';
import '../models/reminder_data.dart';
import '../screens/add_reminder_page.dart';
import '../services/reminder_repository.dart';
import '../theme/app_design.dart';

/// A list-item card displaying a single reminder.
///
/// Shows a coloured category icon on the left, the reminder title and
/// description in the centre, and the time plus a category badge on the right.
class ReminderCard extends StatelessWidget {
  /// Creates a [ReminderCard].
  const ReminderCard({super.key, required this.reminder});

  /// The reminder data to display.
  final ReminderData reminder;

  @override
  Widget build(BuildContext context) {
    final catColor = reminder.category.color;
    final hour = reminder.time.hourOfPeriod == 0 ? 12 : reminder.time.hourOfPeriod;
    final minute = reminder.time.minute.toString().padLeft(2, '0');
    final period = reminder.time.period == DayPeriod.am ? 'AM' : 'PM';
    final timeStr = '$hour:$minute $period';

    return Dismissible(
      key: Key(reminder.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppDesign.spaceLg),
        decoration: BoxDecoration(
          color: AppDesign.error,
          borderRadius: BorderRadius.circular(AppDesign.radiusLg),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white, size: 28),
      ),
      confirmDismiss: (direction) {
        return showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppDesign.card,
            title: const Text('Delete Reminder',
                style: TextStyle(color: Colors.white)),
            content: const Text(
                'Are you sure you want to delete this reminder?',
                style: TextStyle(color: AppDesign.onSurfaceDim)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel',
                    style: TextStyle(color: AppDesign.onSurface)),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Delete',
                    style: TextStyle(color: AppDesign.error)),
              ),
            ],
          ),
        );
      },
      onDismissed: (direction) {
        ReminderRepository.instance.delete(reminder.id);

        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Reminder deleted',
                style: TextStyle(color: Colors.white)),
            duration: const Duration(seconds: 5),
            backgroundColor: AppDesign.cardLight,
            action: SnackBarAction(
              label: 'Undo',
              textColor: AppDesign.accentLight,
              onPressed: () {
                ReminderRepository.instance.add(reminder);
              },
            ),
          ),
        );
      },
      child: Material(
        color: AppDesign.card,
        borderRadius: BorderRadius.circular(AppDesign.radiusLg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppDesign.radiusLg),
          onTap: () async {
            final result = await Navigator.of(context).push<ReminderData>(
              PageRouteBuilder<ReminderData>(
                pageBuilder: (context, animation, secondaryAnimation) =>
                    AddReminderPage(existingReminder: reminder),
                transitionsBuilder: (context, animation, secondaryAnimation, child) {
                  final tween = Tween(
                    begin: const Offset(0, 1),
                    end: Offset.zero,
                  ).chain(CurveTween(curve: Curves.easeOutCubic));
                  return SlideTransition(
                    position: animation.drive(tween),
                    child: child,
                  );
                },
                transitionDuration: AppDesign.animMedium,
              ),
            );

            if (result != null) {
              await ReminderRepository.instance.update(result);
            }
          },
          child: Container(
            padding: const EdgeInsets.all(AppDesign.spaceMd),
            child: Row(
        children: [
          // ── Category icon circle ──
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: catColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              reminder.category.icon,
              color: catColor,
              size: 22,
            ),
          ),

          const SizedBox(width: AppDesign.spaceSm + 4),

          // ── Title & description ──
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reminder.title,
                  style: const TextStyle(
                    color: AppDesign.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (reminder.description.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    reminder.description,
                    style: const TextStyle(
                      color: AppDesign.onSurfaceDim,
                      fontSize: 12,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(width: AppDesign.spaceSm),

          // ── Time & category badge ──
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                timeStr,
                style: const TextStyle(
                  color: AppDesign.onSurfaceDim,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: catColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppDesign.radiusFull),
                ),
                child: Text(
                  reminder.category.label,
                  style: TextStyle(
                    color: catColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
          ),
        ),
      ),
    );
  }
}
