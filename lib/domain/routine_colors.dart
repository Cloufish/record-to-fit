/// Per-routine colours: a fixed palette of Material 600-ish hues that stay
/// readable on both light and dark surfaces (white glyphs on top of them too).
library;

import 'dart:ui' show Color;

const routineColors = <Color>[
  Color(0xFF1E88E5), // blue
  Color(0xFF43A047), // green
  Color(0xFFFB8C00), // orange
  Color(0xFF8E24AA), // purple
  Color(0xFF00897B), // teal
  Color(0xFFD81B60), // pink
  Color(0xFFFFB300), // amber
  Color(0xFF3949AB), // indigo
];

/// Fill for trained days that used no routine (an empty workout).
const neutralMarkColor = Color(0xFF757575);

/// The colour at palette [index], wrapping out-of-range values.
Color routineColorAt(int index) => routineColors[index % routineColors.length];

/// Lowest palette index not in [used]; index 0 again once all are taken.
int autoColorIndex(Set<int> used) {
  for (var i = 0; i < routineColors.length; i++) {
    if (!used.contains(i)) return i;
  }
  return 0;
}
