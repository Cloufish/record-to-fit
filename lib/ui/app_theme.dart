import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app_shell.dart';
import '../data/providers.dart';
import '../domain/appearance.dart';

ThemeMode themeModeFor(AppearanceMode mode) => switch (mode) {
  AppearanceMode.system => ThemeMode.system,
  AppearanceMode.light => ThemeMode.light,
  AppearanceMode.dark || AppearanceMode.black => ThemeMode.dark,
};

/// The theme for [brightness]. [wallpaper] is the OS colour scheme for that
/// brightness; it is used only when the appearance asks for wallpaper colours
/// and the platform provides it, otherwise the chosen accent seeds the scheme.
/// Black mode turns the dark scheme's surfaces pure black, whatever the colours.
ThemeData buildTheme(
  Appearance appearance,
  Brightness brightness, [
  ColorScheme? wallpaper,
]) {
  var scheme = appearance.dynamic && wallpaper != null
      ? wallpaper
      : ColorScheme.fromSeed(
          seedColor: appearance.accent.color,
          brightness: brightness,
        );
  if (appearance.mode == AppearanceMode.black &&
      brightness == Brightness.dark) {
    scheme = scheme.copyWith(
      surface: const Color(0xFF000000),
      surfaceDim: const Color(0xFF000000),
      surfaceBright: const Color(0xFF1C1C1C),
      surfaceContainerLowest: const Color(0xFF000000),
      surfaceContainerLow: const Color(0xFF080808),
      surfaceContainer: const Color(0xFF0D0D0D),
      surfaceContainerHigh: const Color(0xFF131313),
      surfaceContainerHighest: const Color(0xFF191919),
    );
  }
  final base = ThemeData(colorScheme: scheme);
  if (appearance.mode != AppearanceMode.black ||
      brightness != Brightness.dark) {
    return base;
  }
  // Near-black containers vanish on #000, so outline them thinly.
  final edge = BorderSide(color: scheme.outlineVariant);
  return base.copyWith(
    cardTheme: CardThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: edge,
      ),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: edge,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        side: edge,
      ),
    ),
  );
}

/// The app root: watches the appearance and rebuilds the theme live.
class MyAppView extends ConsumerWidget {
  const MyAppView({
    super.key,
    this.home = const AppShell(),
    this.lightWallpaper,
    this.darkWallpaper,
  });

  final Widget home;
  final ColorScheme? lightWallpaper;
  final ColorScheme? darkWallpaper;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(appearanceProvider).value ?? Appearance.defaults;
    return MaterialApp(
      title: 'Record to Fit',
      theme: buildTheme(a, Brightness.light, lightWallpaper),
      darkTheme: buildTheme(a, Brightness.dark, darkWallpaper),
      themeMode: themeModeFor(a.mode),
      home: home,
    );
  }
}

/// [MyAppView] fed with the OS wallpaper colours (ignored unless the user
/// opted in). The tree shape never depends on the setting, so toggling it keeps
/// the navigator, open routes and tab state.
class ThemedApp extends StatelessWidget {
  const ThemedApp({super.key, this.home = const AppShell()});

  final Widget home;

  @override
  Widget build(BuildContext context) => DynamicColorBuilder(
    builder: (light, dark) =>
        MyAppView(home: home, lightWallpaper: light, darkWallpaper: dark),
  );
}
