import 'package:material_ui/material_ui.dart';

/// The app's one typeface: Archivo, a variable font with weight and width
/// axes, bundled so the app stays offline.
const appFontFamily = 'Archivo';

/// [style] at an explicit [weight] (100-900) and [width] (62-125, 100 is
/// normal). A variable font needs the axes set; `fontWeight` alone only fakes
/// a bold.
TextStyle vary(TextStyle? style, {double weight = 400, double width = 100}) =>
    (style ?? const TextStyle()).copyWith(
      fontFamily: appFontFamily,
      fontWeight: FontWeight.values[((weight / 100).round() - 1).clamp(0, 8)],
      fontVariations: [
        FontVariation('wght', weight),
        FontVariation('wdth', width),
      ],
    );

/// Wide, heavy, tabular numerals: the numbers you act on mid-set.
TextStyle numeralStyle(double size, {Color? color}) => vary(
  TextStyle(
    fontSize: size,
    height: 1,
    color: color,
    fontFeatures: const [FontFeature.tabularFigures()],
    letterSpacing: -0.5,
  ),
  weight: 780,
  width: 120,
);

/// Narrow bold for exercise names.
TextStyle titleNarrow(double size, {Color? color}) => vary(
  TextStyle(fontSize: size, height: 1.08, color: color, letterSpacing: -0.2),
  weight: 700,
  width: 78,
);

/// Quiet small labels.
TextStyle labelQuiet(TextStyle? base, {Color? color}) =>
    vary(base?.copyWith(color: color), weight: 560, width: 92);

/// Material's text theme in Archivo, every style with its weight axis set.
TextTheme appTextTheme(TextTheme base) {
  TextStyle? f(TextStyle? s, {double? width}) {
    if (s == null) return null;
    final w = (s.fontWeight ?? FontWeight.w400).value.toDouble();
    return vary(s, weight: w, width: width ?? 100);
  }

  return base.copyWith(
    displayLarge: f(base.displayLarge, width: 110),
    displayMedium: f(base.displayMedium, width: 110),
    displaySmall: f(base.displaySmall, width: 110),
    headlineLarge: f(base.headlineLarge),
    headlineMedium: f(base.headlineMedium),
    headlineSmall: f(base.headlineSmall),
    titleLarge: f(base.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
    titleMedium: f(base.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
    titleSmall: f(base.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
    bodyLarge: f(base.bodyLarge),
    bodyMedium: f(base.bodyMedium),
    bodySmall: f(base.bodySmall),
    labelLarge: f(base.labelLarge?.copyWith(fontWeight: FontWeight.w600)),
    labelMedium: f(base.labelMedium, width: 95),
    labelSmall: f(base.labelSmall, width: 95),
  );
}
