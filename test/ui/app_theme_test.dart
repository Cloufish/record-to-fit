import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/appearance.dart';
import 'package:record_to_fit/domain/routine_colors.dart';
import 'package:record_to_fit/ui/app_theme.dart';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await t.pump();
  }
}

void main() {
  group('buildTheme', () {
    test('black mode has a pure black surface and near-black containers', () {
      final t = buildTheme(
        const Appearance(
          mode: AppearanceMode.black,
          accent: AppAccent.teal,
          dynamic: false,
        ),
        Brightness.dark,
      );
      final s = t.colorScheme;
      expect(s.brightness, Brightness.dark);
      expect(s.surface, const Color(0xFF000000));
      expect(s.surfaceContainerLowest, const Color(0xFF000000));
      expect(t.scaffoldBackgroundColor, const Color(0xFF000000));
      expect(s.surfaceContainer.computeLuminance(), lessThan(0.01));
      expect(s.surfaceContainerHighest.computeLuminance(), lessThan(0.02));
      expect(s.onSurface.computeLuminance(), greaterThan(0.5));
    });

    test('plain dark mode keeps the normal dark surface', () {
      final t = buildTheme(
        const Appearance(
          mode: AppearanceMode.dark,
          accent: AppAccent.teal,
          dynamic: false,
        ),
        Brightness.dark,
      );
      expect(t.colorScheme.surface, isNot(const Color(0xFF000000)));
    });

    test('the accent seeds the scheme and the default is the old teal', () {
      Color primary(AppAccent a) => buildTheme(
        Appearance(mode: AppearanceMode.light, accent: a, dynamic: false),
        Brightness.light,
      ).colorScheme.primary;
      expect(
        primary(AppAccent.teal),
        ColorScheme.fromSeed(seedColor: Colors.teal).primary,
      );
      expect(primary(AppAccent.blue), isNot(primary(AppAccent.teal)));
      expect(primary(AppAccent.red), isNot(primary(AppAccent.blue)));
      expect(AppAccent.values.length, 8);
    });

    test('dynamic colours win when available and fall back when null', () {
      const a = Appearance(
        mode: AppearanceMode.light,
        accent: AppAccent.pink,
        dynamic: true,
      );
      final wallpaper = ColorScheme.fromSeed(
        seedColor: const Color(0xFF123456),
      );
      expect(buildTheme(a, Brightness.light, wallpaper).colorScheme, wallpaper);
      expect(
        buildTheme(a, Brightness.light, null).colorScheme.primary,
        ColorScheme.fromSeed(seedColor: AppAccent.pink.color).primary,
      );
    });

    test('dynamic colours are ignored while the option is off', () {
      const a = Appearance(
        mode: AppearanceMode.light,
        accent: AppAccent.pink,
        dynamic: false,
      );
      final wallpaper = ColorScheme.fromSeed(
        seedColor: const Color(0xFF123456),
      );
      expect(
        buildTheme(a, Brightness.light, wallpaper).colorScheme.primary,
        isNot(wallpaper.primary),
      );
    });

    test('black mode also applies on top of wallpaper colours', () {
      final wallpaper = ColorScheme.fromSeed(
        seedColor: const Color(0xFF123456),
        brightness: Brightness.dark,
      );
      final t = buildTheme(
        const Appearance(
          mode: AppearanceMode.black,
          accent: AppAccent.teal,
          dynamic: true,
        ),
        Brightness.dark,
        wallpaper,
      );
      expect(t.colorScheme.surface, const Color(0xFF000000));
      expect(t.colorScheme.primary, wallpaper.primary);
    });

    test('semantic colours do not follow the accent', () {
      Color error(AppAccent a) => buildTheme(
        Appearance(mode: AppearanceMode.light, accent: a, dynamic: false),
        Brightness.light,
      ).colorScheme.error;
      for (final a in AppAccent.values) {
        expect(error(a), error(AppAccent.teal));
      }
      expect(routineColors.first, const Color(0xFF1E88E5));
      expect(trainedFallbackColor, const Color(0xFF2E7D32));
    });

    test('themeModeFor maps the appearance mode', () {
      expect(themeModeFor(AppearanceMode.system), ThemeMode.system);
      expect(themeModeFor(AppearanceMode.light), ThemeMode.light);
      expect(themeModeFor(AppearanceMode.dark), ThemeMode.dark);
      expect(themeModeFor(AppearanceMode.black), ThemeMode.dark);
    });
  });

  testWidgets('MaterialApp theme follows the stored appearance live', (
    t,
  ) async {
    final db = AppDatabase.forTesting();
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MyAppView(home: SizedBox()),
      ),
    );
    await _settle(t);
    MaterialApp app() => t.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app().themeMode, ThemeMode.system);
    expect(
      app().theme!.colorScheme.primary,
      ColorScheme.fromSeed(seedColor: Colors.teal).primary,
    );

    final repo = ProviderScope.containerOf(t.element(find.byType(MaterialApp)))
        .read(settingsRepoProvider);
    await t.runAsync(() => repo.setAppearanceMode(AppearanceMode.black));
    await t.runAsync(() => repo.setAppAccent(AppAccent.indigo));
    await _settle(t);
    expect(app().themeMode, ThemeMode.dark);
    expect(app().darkTheme!.colorScheme.surface, const Color(0xFF000000));
    expect(
      app().darkTheme!.colorScheme.primary,
      isNot(
        ColorScheme.fromSeed(
          seedColor: Colors.teal,
          brightness: Brightness.dark,
        ).primary,
      ),
    );
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  });

  test('black mode outlines cards and dialogs; other modes do not', () {
    const black = Appearance(
      mode: AppearanceMode.black,
      accent: AppAccent.teal,
      dynamic: false,
    );
    final t = buildTheme(black, Brightness.dark);
    final shape = t.cardTheme.shape! as RoundedRectangleBorder;
    expect(shape.side.color, t.colorScheme.outlineVariant);
    expect(t.dialogTheme.shape, isNotNull);
    expect(
      buildTheme(Appearance.defaults, Brightness.dark).cardTheme.shape,
      isNull,
    );
  });

  testWidgets('toggling wallpaper colours keeps the navigator and routes', (
    t,
  ) async {
    final db = AppDatabase.forTesting();
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: ThemedApp(
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => Navigator.of(c).push(
                MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: Text('pushed')),
                ),
              ),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await _settle(t);
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    expect(find.text('pushed'), findsOneWidget);
    final repo = ProviderScope.containerOf(t.element(find.text('pushed')))
        .read(settingsRepoProvider);
    await t.runAsync(() => repo.setDynamicColor(true));
    await _settle(t);
    expect(find.text('pushed'), findsOneWidget);
    await t.runAsync(() => repo.setDynamicColor(false));
    await _settle(t);
    expect(find.text('pushed'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  });
}
