import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/plates.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/units.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/platform/workout_service.dart';
import 'package:record_to_fit/ui/settings/settings_screen.dart';
import 'package:record_to_fit/ui/workout/workout_tab.dart';

class _Alarm implements RestAlarmScheduler {
  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) async {}
  @override
  Future<void> cancel() async {}
  @override
  Future<void> clearShown() async {}
}

class _Service implements WorkoutService {
  @override
  Future<void> show(WorkoutNotice notice) async {}
  @override
  Future<void> stop() async {}
}

class _Granted implements PermissionChecker {
  @override
  Future<Map<PermissionItem, bool>> checkAll() async => {
    for (final p in PermissionItem.values) p: true,
  };
  @override
  Future<void> request(PermissionItem item) async {}
  @override
  Future<void> acknowledgeColorOs() async {}
}

void main() {
  late AppDatabase db;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> teardown(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  Future<void> insertExercise(String id, String? equipment) => db
      .into(db.exercises)
      .insert(
        ExercisesCompanion.insert(
          id: id,
          name: 'Ex $id',
          category: 'strength',
          primaryMuscles: const ['chest'],
          secondaryMuscles: const [],
          instructions: const [],
          images: const [],
          setType: SetType.weightReps,
          isCustom: false,
          equipment: Value(equipment),
        ),
      );

  Future<void> startWorkoutWith(WidgetTester t, String? equipment) async {
    db = AppDatabase.forTesting();
    await insertExercise('a', equipment);
    final routines = RoutineRepo(db);
    final id = await routines.create('Day');
    await routines.addExercise(id, 'a');
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          restAlarmProvider.overrideWithValue(_Alarm()),
          workoutServiceProvider.overrideWithValue(_Service()),
          permissionCheckerProvider.overrideWithValue(_Granted()),
        ],
        child: const MaterialApp(home: WorkoutTab()),
      ),
    );
    await settle(t);
    await t.tap(find.text('Start'));
    await settle(t);
  }

  testWidgets('barbell exercise shows the plate line under the weight', (
    t,
  ) async {
    await startWorkoutWith(t, 'barbell');
    await t.enterText(find.byKey(const Key('weight-field')), '100');
    await settle(t);
    expect(find.text('🏋 per side: 25 + 15'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('e-z curl bar uses the EZ bar weight', (t) async {
    await startWorkoutWith(t, 'e-z curl bar');
    await t.enterText(find.byKey(const Key('weight-field')), '40');
    await settle(t);
    expect(find.text('🏋 per side: 15'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('dumbbell exercise shows no plate line', (t) async {
    await startWorkoutWith(t, 'dumbbell');
    await t.enterText(find.byKey(const Key('weight-field')), '100');
    await settle(t);
    expect(find.byKey(const Key('plate-line')), findsNothing);
    await teardown(t);
  });

  testWidgets('settings edit bar weight and plate stock', (t) async {
    db = AppDatabase.forTesting();
    t.view.physicalSize = const Size(800, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await settle(t);
    final repo = ProviderScope.containerOf(
      t.element(find.byType(SettingsScreen)),
    ).read(settingsRepoProvider);
    Future<PlateConfig> config() async =>
        (await t.runAsync(() => repo.plateConfig(WeightUnit.kg)))!;

    await t.scrollUntilVisible(
      find.byKey(const Key('plate-bar')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.byKey(const Key('plate-bar')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('plate-number-field')), '15');
    await t.tap(find.text('Save'));
    await settle(t);
    expect((await config()).barWeight, 15);

    await t.tap(find.byKey(const Key('plate-minus-25')));
    await settle(t);
    expect((await config()).inventory[25], 3);

    await t.tap(find.byKey(const Key('plate-remove-1.25')));
    await settle(t);
    expect((await config()).inventory.containsKey(1.25), isFalse);

    await t.tap(find.byKey(const Key('plate-add')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('plate-number-field')), '0.5');
    await t.tap(find.text('Save'));
    await settle(t);
    expect((await config()).inventory[0.5], 1);

    await t.tap(find.byKey(const Key('plate-reset')));
    await settle(t);
    expect(await config(), PlateConfig.defaults(WeightUnit.kg));
    await teardown(t);
  });

  testWidgets('dialog rejects tiny and non-finite sizes; cap of 10 sizes', (
    t,
  ) async {
    db = AppDatabase.forTesting();
    t.view.physicalSize = const Size(800, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await settle(t);
    final repo = ProviderScope.containerOf(
      t.element(find.byType(SettingsScreen)),
    ).read(settingsRepoProvider);
    await t.scrollUntilVisible(
      find.byKey(const Key('plate-add')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    for (final bad in ['0.004', 'NaN', 'Infinity', '0.1']) {
      await t.tap(find.byKey(const Key('plate-add')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('plate-number-field')), bad);
      await t.tap(find.text('Save'));
      await t.pump();
      expect(find.textContaining('Enter a number from'), findsOneWidget);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
    }
    // 7 default sizes; add 3 to reach the cap, then Add is disabled.
    for (final v in ['0.5', '0.75', '3']) {
      await t.tap(find.byKey(const Key('plate-add')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('plate-number-field')), v);
      await t.tap(find.text('Save'));
      await settle(t);
    }
    final config = await t.runAsync(() => repo.plateConfig(WeightUnit.kg));
    expect(config!.inventory.length, PlateConfig.maxSizes);
    expect(
      t.widget<ListTile>(find.byKey(const Key('plate-add'))).enabled,
      isFalse,
    );
    await teardown(t);
  });
}
