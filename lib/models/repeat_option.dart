/// Available repeat frequencies for a reminder.
enum RepeatOption { never, daily, weekly, monthly, yearly, custom }

/// Extension to provide user-facing labels for [RepeatOption].
extension RepeatOptionExt on RepeatOption {
  String get label => switch (this) {
    RepeatOption.never => 'Never',
    RepeatOption.daily => 'Daily',
    RepeatOption.weekly => 'Weekly',
    RepeatOption.monthly => 'Monthly',
    RepeatOption.yearly => 'Yearly',
    RepeatOption.custom => 'Custom',
  };
}
