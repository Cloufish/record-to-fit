import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/body_profile_migration.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/body_fat.dart';
import 'package:record_to_fit/ui/settings/body_profile_screen.dart';

void main() {
  late AppDatabase db;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump();
    }
  }

  Future<void> pumpScreen(WidgetTester t) async {
    db = AppDatabase.forTesting();
    await t.runAsync(() => migrateBodyProfile(db));
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: BodyProfileScreen()),
      ),
    );
    await settle(t);
  }

  Future<void> tearDownScreen(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  dynamic repoOf(WidgetTester t) =>
      ProviderScope.containerOf(t.element(find.byType(BodyProfileScreen)))
          .read(settingsRepoProvider);

  testWidgets('saves sex and a valid height', (t) async {
    await pumpScreen(t);
    await t.tap(find.text('Female'));
    await t.pump();
    await t.enterText(find.byKey(const Key('height-field')), '172.5');
    await t.tap(find.text('Save'));
    await settle(t);
    final p = await t.runAsync(() => repoOf(t).bodyProfile());
    expect(p.sex, Sex.female);
    expect(p.heightCm, 172.5);
    await tearDownScreen(t);
  });

  testWidgets('rejects height outside 100-250 cm and saves nothing', (t) async {
    await pumpScreen(t);
    for (final bad in ['99', '251', 'abc']) {
      await t.enterText(find.byKey(const Key('height-field')), bad);
      await t.tap(find.text('Save'));
      await settle(t);
      expect(find.text('Enter 100-250 cm'), findsOneWidget);
    }
    final p = await t.runAsync(() => repoOf(t).bodyProfile());
    expect(p.heightCm, isNull);
    await tearDownScreen(t);
  });

  testWidgets('role pickers show the migrated mapping and can be re-picked', (
    t,
  ) async {
    await pumpScreen(t);
    await t.tap(find.byKey(const Key('role-waist')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Chest').last);
    await t.pump();
    await t.enterText(find.byKey(const Key('height-field')), '180');
    await t.tap(find.text('Save'));
    await settle(t);
    final chest = (await t.runAsync(
      () => db.select(db.measurementTypes).get(),
    ))!.firstWhere((m) => m.name == 'Chest').id;
    final roles = await t.runAsync(() => repoOf(t).measurementRoles());
    expect(roles.waist, chest);
    await tearDownScreen(t);
  });

  testWidgets('body fat % role can be picked and saved', (t) async {
    await pumpScreen(t);
    final key = find.byKey(const Key('role-bodyfat'));
    await t.ensureVisible(key);
    await t.tap(key);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Chest').last);
    await t.pump();
    await t.tap(find.text('Save'));
    await settle(t);
    final chest = (await t.runAsync(
      () => db.select(db.measurementTypes).get(),
    ))!.firstWhere((m) => m.name == 'Chest').id;
    final roles = await t.runAsync(() => repoOf(t).measurementRoles());
    expect(roles.bodyFat, chest);
    await tearDownScreen(t);
  });
}
