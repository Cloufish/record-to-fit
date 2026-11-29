import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/muscles.dart';
import 'package:record_to_fit/domain/units.dart';
import 'package:record_to_fit/ui/settings/settings_screen.dart';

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
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await settle(t);
  }

  Future<void> tearDownScreen(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  testWidgets('switching to lb persists', (t) async {
    await pumpScreen(t);
    final repo = ProviderScope.containerOf(
      t.element(find.byType(SettingsScreen)),
    ).read(settingsRepoProvider);
    await t.tap(find.text('lb'));
    await settle(t);
    expect(await t.runAsync(repo.weightUnit), WeightUnit.lb);
    await tearDownScreen(t);
  });

  testWidgets('turning a group target off stores null', (t) async {
    await pumpScreen(t);
    final repo = ProviderScope.containerOf(
      t.element(find.byType(SettingsScreen)),
    ).read(settingsRepoProvider);
    await t.runAsync(() => repo.setThreshold(MuscleGroup.neck, 4));
    await settle(t);
    await t.scrollUntilVisible(
      find.text('Neck'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.text('Neck'));
    await t.pumpAndSettle();
    await t.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(Switch),
      ),
    );
    await t.pump();
    await t.tap(find.text('Save'));
    await settle(t);
    expect((await t.runAsync(repo.thresholds))![MuscleGroup.neck], isNull);
    await tearDownScreen(t);
  });

  testWidgets('editing a target saves the number; out of range is rejected', (
    t,
  ) async {
    await pumpScreen(t);
    final repo = ProviderScope.containerOf(
      t.element(find.byType(SettingsScreen)),
    ).read(settingsRepoProvider);
    await t.scrollUntilVisible(
      find.text('Chest'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.text('Chest'));
    await t.pump();
    await t.tap(find.text('Chest'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '0');
    await t.tap(find.text('Save'));
    await t.pump();
    expect(find.text('Enter 1-50'), findsOneWidget);
    await t.enterText(find.byType(TextField), '14');
    await t.tap(find.text('Save'));
    await settle(t);
    expect((await t.runAsync(repo.thresholds))![MuscleGroup.chest], 14);
    await tearDownScreen(t);
  });

  testWidgets('reset to defaults restores thresholds', (t) async {
    await pumpScreen(t);
    final repo = ProviderScope.containerOf(
      t.element(find.byType(SettingsScreen)),
    ).read(settingsRepoProvider);
    await t.runAsync(() => repo.setThreshold(MuscleGroup.chest, 3));
    await settle(t);
    await t.scrollUntilVisible(
      find.text('Reset to defaults'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.text('Reset to defaults'));
    await t.pump();
    await t.tap(find.text('Reset to defaults'));
    await settle(t);
    expect(await t.runAsync(repo.thresholds), defaultThresholds);
    await tearDownScreen(t);
  });

  testWidgets('progression: switch persists and the step is edited in the '
      'chosen unit', (t) async {
    await pumpScreen(t);
    final repo = ProviderScope.containerOf(
      t.element(find.byType(SettingsScreen)),
    ).read(settingsRepoProvider);
    await t.scrollUntilVisible(
      find.byKey(const Key('progression-enabled')),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.byKey(const Key('progression-enabled')));
    await t.pump();
    await t.tap(find.byKey(const Key('progression-enabled')));
    await settle(t);
    expect((await t.runAsync(repo.progressionSettings))!.enabled, isFalse);

    await t.tap(find.byKey(const Key('progression-step')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('progression-step-field')), '0');
    await t.tap(find.text('Save'));
    await t.pump();
    expect(find.text('The step must be above 0'), findsOneWidget);
    await t.enterText(find.byKey(const Key('progression-step-field')), '25');
    await t.tap(find.text('Save'));
    await t.pump();
    expect(find.text('The step can be at most 20 kg'), findsOneWidget);
    await t.enterText(find.byKey(const Key('progression-step-field')), '1,25');
    await t.tap(find.text('Save'));
    await settle(t);
    expect((await t.runAsync(repo.progressionSettings))!.weightStepKg, 1.25);
    expect(find.text('1.3 kg'), findsOneWidget);
    await tearDownScreen(t);
  });
}
