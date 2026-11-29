import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/appearance.dart';
import 'package:record_to_fit/ui/settings/settings_screen.dart';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await t.pump();
  }
}

void main() {
  testWidgets(
    'settings: choosing mode, accent and wallpaper colours persists',
    (t) async {
      final db = AppDatabase.forTesting();
      await t.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await _settle(t);
      final repo = ProviderScope.containerOf(
        t.element(find.byType(SettingsScreen)),
      ).read(settingsRepoProvider);

      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('System default'), findsOneWidget);
      await t.tap(find.text('Black'));
      await _settle(t);
      expect((await t.runAsync(repo.appearance))!.mode, AppearanceMode.black);

      await t.tap(find.byKey(const Key('accent-purple')));
      await _settle(t);
      expect((await t.runAsync(repo.appearance))!.accent, AppAccent.purple);

      await t.tap(find.byKey(const Key('dynamic-color')));
      await _settle(t);
      expect((await t.runAsync(repo.appearance))!.dynamic, isTrue);

      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 1));
      await t.runAsync(db.close);
    },
  );
}
