/// How the app looks: light/dark mode, accent colour and wallpaper colours.
library;

import 'dart:ui' show Color;

enum AppearanceMode {
  system('System default'),
  light('Light'),
  dark('Dark'),
  black('Black');

  const AppearanceMode(this.label);

  final String label;
}

/// Seed colours for the app theme. Teal is the original and the default.
enum AppAccent {
  teal('Teal', Color(0xFF009688)),
  blue('Blue', Color(0xFF2196F3)),
  indigo('Indigo', Color(0xFF3F51B5)),
  purple('Purple', Color(0xFF9C27B0)),
  pink('Pink', Color(0xFFE91E63)),
  red('Red', Color(0xFFF44336)),
  orange('Orange', Color(0xFFFF9800)),
  green('Green', Color(0xFF4CAF50));

  const AppAccent(this.label, this.color);

  final String label;
  final Color color;
}

class Appearance {
  const Appearance({
    required this.mode,
    required this.accent,
    required this.dynamic,
  });

  static const defaults = Appearance(
    mode: AppearanceMode.system,
    accent: AppAccent.teal,
    dynamic: false,
  );

  final AppearanceMode mode;
  final AppAccent accent;

  /// Use the wallpaper colours (Android 12+) instead of [accent].
  final bool dynamic;

  @override
  bool operator ==(Object other) =>
      other is Appearance &&
      other.mode == mode &&
      other.accent == accent &&
      other.dynamic == dynamic;

  @override
  int get hashCode => Object.hash(mode, accent, dynamic);
}
