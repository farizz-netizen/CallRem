import 'package:flutter/material.dart';

import '../theme/app_design.dart';

/// Custom bottom navigation bar with four tabs.
///
/// Tabs: Home, Calendar, Categories, Settings.
/// Uses the app's dark theme with [AppDesign.accent] for the active tab.
class BottomNavBar extends StatelessWidget {
  /// Creates a [BottomNavBar].
  const BottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  /// Index of the currently selected tab (0–3).
  final int currentIndex;

  /// Callback invoked when a tab is tapped.
  final ValueChanged<int> onTap;

  static const _items = [
    _NavItem(icon: Icons.home_rounded, label: 'Home'),
    _NavItem(icon: Icons.calendar_month_rounded, label: 'Calendar'),
    _NavItem(icon: Icons.apps_rounded, label: 'Categories'),
    _NavItem(icon: Icons.settings_rounded, label: 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppDesign.card,
        border: Border(
          top: BorderSide(color: AppDesign.divider, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppDesign.spaceSm),
          child: Row(
            children: List.generate(_items.length, (index) {
              final item = _items[index];
              final isActive = index == currentIndex;

              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(index),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: AppDesign.animFast,
                        child: Icon(
                          item.icon,
                          color: isActive
                              ? AppDesign.accent
                              : AppDesign.onSurfaceMuted,
                          size: 24,
                        ),
                      ),
                      const SizedBox(height: AppDesign.spaceXs),
                      Text(
                        item.label,
                        style: TextStyle(
                          color: isActive
                              ? AppDesign.accent
                              : AppDesign.onSurfaceMuted,
                          fontSize: 11,
                          fontWeight:
                              isActive ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// Internal data holder for a navigation bar item.
class _NavItem {
  const _NavItem({required this.icon, required this.label});
  final IconData icon;
  final String label;
}
