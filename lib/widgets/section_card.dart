import 'package:flutter/material.dart';

import '../theme/app_design.dart';

/// A dark card container used across screens.
///
/// Wraps [child] in a rounded container with the app's card background
/// colour and consistent padding.
class SectionCard extends StatelessWidget {
  /// Creates a [SectionCard].
  const SectionCard({super.key, required this.child, this.padding});

  /// The widget displayed inside the card.
  final Widget child;

  /// Optional override for the default padding.
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(AppDesign.spaceMd),
      decoration: BoxDecoration(
        color: AppDesign.card,
        borderRadius: BorderRadius.circular(AppDesign.radiusLg),
      ),
      child: child,
    );
  }
}
