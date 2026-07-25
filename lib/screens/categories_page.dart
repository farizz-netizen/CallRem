/// Categories page for the CallRem app.
///
/// Displays all reminder categories as cards in a grid layout.
/// Tapping a category shows the reminders belonging to that category.
library;

import 'package:flutter/material.dart';

import '../models/reminder_category.dart';
import '../models/reminder_data.dart';
import '../services/reminder_repository.dart';
import '../theme/app_design.dart';
import '../widgets/animated_section.dart';
import '../widgets/reminder_card.dart';

/// The Categories tab displaying all reminder categories.
///
/// Shows a 2-column grid of category cards, each with the category's
/// icon, name, colour, and reminder count. Tapping a card expands
/// a detail view listing the reminders in that category.
class CategoriesPage extends StatefulWidget {
  /// Creates a [CategoriesPage].
  const CategoriesPage({super.key});

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  ReminderCategory? _selectedCategory;

  /// All reminders from persistent storage.
  List<ReminderData> get _reminders =>
      ReminderRepository.instance.reminders.value;

  int _countFor(ReminderCategory cat) =>
      _reminders.where((r) => r.category == cat).length;

  List<ReminderData> _remindersFor(ReminderCategory cat) =>
      _reminders.where((r) => r.category == cat).toList();

  @override
  Widget build(BuildContext context) {
    // Rebuild whenever the reminder list changes.
    return ValueListenableBuilder<List<ReminderData>>(
      valueListenable: ReminderRepository.instance.reminders,
      builder: (context, value, child) {
        return Scaffold(
          backgroundColor: AppDesign.background,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header ──
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppDesign.spaceMd,
                    AppDesign.spaceMd,
                    AppDesign.spaceMd,
                    AppDesign.spaceXs,
                  ),
                  child: Row(
                    children: [
                      const Text(
                        'Categories',
                        style: TextStyle(
                          color: AppDesign.onSurface,
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppDesign.accent.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          onPressed: () {},
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.add_rounded,
                            color: AppDesign.accent,
                            size: 22,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Subtitle ──
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDesign.spaceMd,
                  ),
                  child: Text(
                    '${_reminders.length} reminders across'
                    ' ${ReminderCategory.values.length} categories',
                    style: const TextStyle(
                      color: AppDesign.onSurfaceDim,
                      fontSize: 13,
                    ),
                  ),
                ),

                const SizedBox(height: AppDesign.spaceMd),

                // ── Category grid or detail ──
                Expanded(
                  child: _selectedCategory == null
                      ? _buildGrid()
                      : _buildDetail(_selectedCategory!),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── Grid view showing all categories ──────────────────────────────────

  Widget _buildGrid() {
    final categories = ReminderCategory.values;
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: AppDesign.spaceMd),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: AppDesign.spaceSm + 4,
        crossAxisSpacing: AppDesign.spaceSm + 4,
        childAspectRatio: 1.55,
      ),
      itemCount: categories.length,
      itemBuilder: (context, index) {
        final cat = categories[index];
        final count = _countFor(cat);
        return AnimatedSection(
          delay: index,
          child: _CategoryCard(
            category: cat,
            count: count,
            onTap: () => setState(() => _selectedCategory = cat),
          ),
        );
      },
    );
  }

  // ── Detail view showing reminders for a selected category ─────────────

  Widget _buildDetail(ReminderCategory cat) {
    final items = _remindersFor(cat);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Back row + category header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDesign.spaceMd),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => setState(() => _selectedCategory = null),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppDesign.card,
                    borderRadius: BorderRadius.circular(AppDesign.radiusSm),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.arrow_back_rounded,
                    color: AppDesign.onSurface,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: AppDesign.spaceSm + 4),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: cat.color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(cat.icon, color: cat.color, size: 18),
              ),
              const SizedBox(width: AppDesign.spaceSm),
              Text(
                cat.label,
                style: const TextStyle(
                  color: AppDesign.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: cat.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppDesign.radiusFull),
                ),
                child: Text(
                  '${items.length} reminder${items.length == 1 ? '' : 's'}',
                  style: TextStyle(
                    color: cat.color,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: AppDesign.spaceMd),

        // Reminder list
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        cat.icon,
                        size: 48,
                        color: AppDesign.onSurfaceMuted.withValues(alpha: 0.4),
                      ),
                      const SizedBox(height: AppDesign.spaceSm),
                      const Text(
                        'No reminders in this category',
                        style: TextStyle(
                          color: AppDesign.onSurfaceDim,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDesign.spaceMd,
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    return AnimatedSection(
                      delay: index,
                      child: Padding(
                        padding: const EdgeInsets.only(
                          bottom: AppDesign.spaceSm,
                        ),
                        child: ReminderCard(reminder: items[index]),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// A single category card for the grid layout.
class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.count,
    required this.onTap,
  });

  final ReminderCategory category;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = category.color;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppDesign.spaceMd),
        decoration: BoxDecoration(
          color: AppDesign.card,
          borderRadius: BorderRadius.circular(AppDesign.radiusLg),
          border: Border.all(
            color: color.withValues(alpha: 0.12),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(category.icon, color: color, size: 20),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppDesign.radiusFull),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              category.label,
              style: const TextStyle(
                color: AppDesign.onSurface,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$count reminder${count == 1 ? '' : 's'}',
              style: const TextStyle(
                color: AppDesign.onSurfaceDim,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
