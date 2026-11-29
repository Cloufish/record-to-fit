import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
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
  testWidgets('settings: sound at rest end is off by default and persists', (
    t,
  ) async {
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
    final tile = find.byKey(const Key('rest-sound'));
    await t.scrollUntilVisible(
      tile,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Sound at rest end'), findsOneWidget);
    expect(t.widget<SwitchListTile>(tile).value, isFalse);
    await t.ensureVisible(tile);
    await t.pump();
    await t.tap(tile);
    await _settle(t);
    expect(await t.runAsync(repo.restSoundEnabled), isTrue);
    expect(t.widget<SwitchListTile>(tile).value, isTrue);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  });
}
