// Renders the screenshots in docs/guide from the real screens with made-up
// data:
//
//   flutter test tool/guide_screenshots_test.dart
//
// Lives outside test/, so the normal test run and CI skip it. See
// screenshot_kit.dart.
import 'dart:io';

import 'package:drift/drift.dart' show BooleanExpressionOperators, Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/app_shell.dart';
import 'package:record_to_fit/data/body_fat_migration.dart';
import 'package:record_to_fit/data/body_profile_migration.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/exercise_repo.dart';
import 'package:record_to_fit/data/measurement_repo.dart';
import 'package:record_to_fit/data/plan_repo.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/body_fat.dart';
import 'package:record_to_fit/domain/routine_import.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/ui/library/custom_exercise_form.dart';
import 'package:record_to_fit/ui/library/exercise_detail_screen.dart';
import 'package:record_to_fit/ui/progress/achievements_screen.dart';
import 'package:record_to_fit/ui/progress/fitness_profile_screen.dart';
import 'package:record_to_fit/ui/progress/measurements_screen.dart';
import 'package:record_to_fit/ui/routines/routine_editor_screen.dart';
import 'package:record_to_fit/ui/settings/body_profile_screen.dart';
import 'package:record_to_fit/ui/settings/controller_settings_screen.dart';
import 'package:record_to_fit/ui/settings/routine_import_screen.dart';
import 'package:record_to_fit/ui/workout/permission_checklist_screen.dart';
import 'package:record_to_fit/ui/workout/weekly_plan_screen.dart';
import 'package:record_to_fit/ui/workout/workout_detail_screen.dart';
import 'package:record_to_fit/ui/workout/workout_summary_screen.dart';

import 'screenshot_kit.dart';

/// The last workout in the sample data: Push day on Monday 14 December.
const _lastWorkout = 76;

/// More sample data for the pictures in docs/guide: a linked warm-up routine,
/// cardio, stretching, notes, body measurements and achievements.
Future<void> _seedGuide(AppDatabase db) async {
  await migrateBodyProfile(db);
  await migrateBodyFatType(db);
  final settings = SettingsRepo(db);
  await settings.setBodyProfile(sex: Sex.male, heightCm: 180);
  await settings.setProgressTab('body');
  final roles = await settings.measurementRoles();
  final measurements = MeasurementRepo(db);
  for (var i = 0; i < 14; i++) {
    await measurements.recordMany({
      roles.waist!: 84 + i * 0.5,
      roles.neck!: 38,
    }, DateTime(2026, 12, 14 - 14 * i, 7));
  }

  await ExerciseRepo(db, Directory.systemTemp).setNote(
    'Barbell_Bench_Press_-_Medium_Grip',
    'Rack pin 4. Shoulder blades back, feet flat.',
  );
  await (db.update(db.workouts)..where((w) => w.id.equals(_lastWorkout))).write(
    const WorkoutsCompanion(
      note: Value('Bench moved well. Slept eight hours.'),
    ),
  );

  // A new best on the bench, for the summary.
  await (db.update(db.workoutSets)..where(
        (s) =>
            s.workoutId.equals(_lastWorkout) &
            s.exerciseId.equals('Barbell_Bench_Press_-_Medium_Grip'),
      ))
      .write(const WorkoutSetsCompanion(weightKg: Value(92.5)));

  final routines = RoutineRepo(db);
  final all = await routines.watchAll().first;
  final push = all.firstWhere((r) => r.routine.name == 'Push day').routine.id;
  final warmUp = await routines.create('Shoulder warm-up');
  for (final id in ['Arm_Circles', 'Cat_Stretch']) {
    final item = await routines.addExercise(warmUp, id);
    await routines.updateItem(
      RoutineExercisesCompanion(
        id: Value(item),
        targetSets: const Value(1),
        restSeconds: const Value(10),
      ),
    );
  }
  await routines.addBlock(push, warmUp);
  final lines = linesOf(await routines.get(push));
  await routines.reorder(push, [lines.last, ...lines.take(lines.length - 1)]);

  final legs = await (db.select(
    db.workouts,
  )..where((w) => w.routineName.equals('Leg day'))).get();
  for (final (i, w) in legs.indexed) {
    for (final (order, id, seconds) in [
      (5, 'Running_Treadmill', 900 + 15 * i),
      (6, 'Cat_Stretch', 240 + 4 * i),
    ]) {
      await db
          .into(db.workoutSets)
          .insert(
            WorkoutSetsCompanion.insert(
              workoutId: w.id,
              exerciseId: id,
              exerciseOrder: order,
              setIndex: 0,
              setType: SetType.timed,
              seconds: Value(seconds),
              completedAt: w.finishedAt!,
            ),
          );
    }
  }
}

/// Puts a plank first in today's Pull day.
Future<void> _seedPlank(AppDatabase db) async {
  final routines = RoutineRepo(db);
  final all = await routines.watchAll().first;
  final pull = all.firstWhere((r) => r.routine.name == 'Pull day').routine.id;
  final plank = await routines.addExercise(pull, 'Plank');
  await routines.updateItem(
    RoutineExercisesCompanion(
      id: Value(plank),
      targetSets: const Value(3),
      targetSeconds: const Value(60),
      restSeconds: const Value(60),
    ),
  );
  final lines = linesOf(await routines.get(pull));
  await routines.reorder(pull, [lines.last, ...lines.take(lines.length - 1)]);
}

/// A skipped, a moved and a missed day, so the calendar shows every mark.
Future<void> _changePlan(AppDatabase db) async {
  final plan = PlanRepo(db, () => now);
  await plan.skip(DateTime(2026, 12, 18));
  await plan.moveDay(DateTime(2026, 12, 21), DateTime(2026, 12, 22));
  final missed =
      await (db.select(db.workouts)
            ..where((w) => w.startedAt.equals(DateTime(2026, 12, 4, 17, 30))))
          .getSingle();
  await (db.delete(db.workouts)..where((w) => w.id.equals(missed.id))).go();
}

/// What Claude might answer: one changed routine and one new one.
const _claudeReply = '''
routines:
  - name: Push day
    times_per_week: 1
    lines:
      - {exercise: Barbell Bench Press - Medium Grip, sets: 5, reps: 5, weight_kg: 92.5, rest_seconds: 180}
      - {exercise: Standing Military Press, sets: 4, reps: 6, weight_kg: 52.5, rest_seconds: 120}
      - {exercise: Triceps Pushdown, sets: 3, reps: 12, weight_kg: 35, rest_seconds: 60}
  - name: Hanging core
    times_per_week: 2
    lines:
      - {exercise: Toes To Bar, sets: 3, reps: 8, rest_seconds: 90, note: "Slow on the way down, no swing"}
      - {exercise: Plank, sets: 3, seconds_per_set: 45, rest_seconds: 60}
new_exercises:
  - {name: Toes To Bar, type: bodyweight_reps, category: strength, primary_muscles: [abdominals]}
''';

class _ImportPreview extends ConsumerStatefulWidget {
  const _ImportPreview();

  @override
  ConsumerState<_ImportPreview> createState() => _ImportPreviewState();
}

class _ImportPreviewState extends ConsumerState<_ImportPreview> {
  late final AppDatabase _db = ref.read(databaseProvider);
  late final _data = (
    _db.select(_db.exercises).get(),
    RoutineRepo(_db).watchAll().first,
  ).wait;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _data,
    builder: (_, s) => switch (s.data) {
      null => const SizedBox(),
      (final exercises, final routines) => RoutineImportScreen(
        file: parseRoutineImport(_claudeReply),
        exercises: exercises,
        routines: routines,
      ),
    },
  );
}

void main() {
  setUpScreenshots();

  void settingsShot(String name, String header) => shot(
    name,
    const AppShell(),
    act: (t) async {
      await openTab(t, 'Settings');
      await toTop(t, find.text(header));
    },
  );

  shot(
    'permissions',
    const PermissionChecklistScreen(),
    missing: {
      PermissionItem.batteryOptimization,
      PermissionItem.colorOsBackground,
    },
  );
  shot(
    'workout-more',
    const AppShell(),
    act: (t) async {
      await start(t);
      for (var i = 0; i < 2; i++) {
        await t.tap(find.byKey(const Key('set-done')));
        await settle(t);
        await t.tap(find.byKey(const Key('rest-skip')));
        await settle(t);
      }
      await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
    },
  );
  shot(
    'set-timer',
    const AppShell(),
    seed: _seedPlank,
    act: (t) async {
      await start(t);
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.byKey(const Key('ready-start')));
      await wait(t, const Duration(seconds: 28));
    },
  );
  shot(
    'summary',
    const WorkoutSummaryScreen(workoutId: _lastWorkout),
    seed: _seedGuide,
  );
  shot(
    'workout-detail',
    const WorkoutDetailScreen(workoutId: _lastWorkout),
    seed: _seedGuide,
  );
  shot(
    'calendar',
    const AppShell(),
    seed: _changePlan,
    act: (t) => toTop(t, find.byKey(const Key('streak-line'))),
  );
  shot(
    'day-sheet',
    const AppShell(),
    act: (t) => t.tap(find.byKey(const Key('day-23')).first),
  );
  shot('weekly-plan', const WeeklyPlanScreen());
  shot(
    'recovery',
    const AppShell(),
    seed: _seedGuide,
    act: (t) => toTop(t, find.byKey(const Key('start-empty'))),
  );
  shot(
    'routines',
    const AppShell(),
    seed: _seedGuide,
    act: (t) => openTab(t, 'Routines'),
  );
  shot(
    'routine-editor',
    const RoutineEditorScreen(routineId: 1),
    seed: _seedGuide,
  );
  shot(
    'routine-item',
    const RoutineEditorScreen(routineId: 1),
    act: (t) => t.tap(find.text('Standing Military Press')),
  );
  shot(
    'batch-edit',
    const RoutineEditorScreen(routineId: 1),
    act: (t) async {
      await t.longPress(find.text('Standing Military Press'));
      await settle(t, 3);
      await t.tap(find.text('Incline Dumbbell Press'));
      await settle(t, 3);
      await t.tap(find.byTooltip('Edit selected'));
    },
  );
  shot('library', const AppShell(), act: (t) => openTab(t, 'Library'));
  shot(
    'library-filters',
    const AppShell(),
    act: (t) async {
      await openTab(t, 'Library');
      await t.tap(find.byTooltip('More filters'));
    },
  );
  shot(
    'exercise-top',
    const ExerciseDetailScreen(exerciseId: 'Barbell_Bench_Press_-_Medium_Grip'),
    seed: _seedGuide,
  );
  shot(
    'custom-exercise',
    const CustomExerciseForm(),
    act: (t) => t.enterText(find.byType(TextField).first, 'Ring row'),
  );
  shot(
    'body',
    const AppShell(),
    seed: _seedGuide,
    act: (t) async {
      await openTab(t, 'Progress');
      await t.tap(find.text('6M'));
    },
  );
  shot('measurements', const LogMeasurementsScreen(), seed: _seedGuide);
  shot('fitness', const FitnessProfileScreen(), seed: _seedGuide);
  shot('achievements', const AchievementsScreen(), seed: _seedGuide);
  shot('import', const _ImportPreview());
  settingsShot('settings', 'Appearance');
  settingsShot('settings-targets', 'Weight unit');
  settingsShot('settings-rest', 'Rest timer');
  settingsShot('settings-plates', 'Plate calculator');
  settingsShot('settings-backup', 'Progression');
  settingsShot('settings-claude', 'Claude');
  shot('controller', const ControllerSettingsScreen());
  shot('body-profile', const BodyProfileScreen(), seed: _seedGuide);
}
