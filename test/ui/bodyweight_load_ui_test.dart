import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/measurement_repo.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/library/exercise_detail_screen.dart';
import 'package:record_to_fit/ui/progress/muscle_volume_screen.dart';
import 'package:record_to_fit/ui/progress/overview_screen.dart';

// Thursday of the week starting Monday 2026-11-23.
final _now = DateTime(2026, 11, 26, 12);

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await t.pump();
  }
}

/// A plank (timed hold, abs primary) done for 45 s this week, with body
/// weight logged before it when [bodyWeight] is set.
Future<AppDatabase> _seed({double? bodyWeight, bool weighted = false}) async {
  final db = AppDatabase.forTesting();
  Future<void> ex(String id, String name, SetType type) => db
      .into(db.exercises)
      .insert(
        ExercisesCompanion.insert(
          id: id,
          name: name,
          category: 'strength',
          primaryMuscles: const ['abdominals'],
          secondaryMuscles: const [],
          instructions: const [],
          images: const [],
          setType: type,
          isCustom: false,
        ),
      );
  await ex('plank', 'Plank', SetType.timed);
  await ex('bench', 'Bench', SetType.weightReps);
  final start = DateTime(2026, 11, 24, 9);
  final w = await db
      .into(db.workouts)
      .insert(
        WorkoutsCompanion.insert(
          startedAt: start,
          finishedAt: Value(start.add(const Duration(minutes: 30))),
        ),
      );
  await db
      .into(db.workoutSets)
      .insert(
        WorkoutSetsCompanion.insert(
          workoutId: w,
          exerciseId: weighted ? 'bench' : 'plank',
          exerciseOrder: 0,
          setIndex: 0,
          setType: weighted ? SetType.weightReps : SetType.timed,
          weightKg: weighted ? const Value(100) : const Value.absent(),
          reps: weighted ? const Value(10) : const Value.absent(),
          seconds: weighted ? const Value.absent() : const Value(45),
          completedAt: start.add(const Duration(minutes: 5)),
        ),
      );
  if (bodyWeight != null) {
    final type = await (db.select(
      db.measurementTypes,
    )..where((t) => t.isBodyWeight.equals(true))).getSingle();
    await MeasurementRepo(db)
        .record(type.id, bodyWeight, DateTime(2026, 11, 28));
  }
  return db;
}

Future<AppDatabase> _pump(
  WidgetTester t,
  Widget home, {
  double? bodyWeight,
  bool weighted = false,
}) async {
  t.view.physicalSize = const Size(800, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final db = await t.runAsync(
    () => _seed(bodyWeight: bodyWeight, weighted: weighted),
  ) as AppDatabase;
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        appDocsDirProvider.overrideWithValue(Directory.systemTemp),
        workoutClockProvider.overrideWithValue(() => _now),
      ],
      child: MaterialApp(home: home),
    ),
  );
  await _settle(t);
  addTearDown(() async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  });
  return db;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final hint = find.byKey(const Key('bodyweight-hint'));

  testWidgets('plank counts on the primary muscle; the later body weight '
      'is used for an earlier set', (t) async {
    await _pump(t, const OverviewScreen(), bodyWeight: 80);
    // Default share 0.7: 0.7 x 80 x 45 / 3 = 840 kg.
    expect(find.text('840 kg'), findsOneWidget);
    expect(hint, findsNothing);
  });

  testWidgets('a share override persists and changes the Overview volume', (
    t,
  ) async {
    final db = await _pump(t, const OverviewScreen(), bodyWeight: 80);
    expect(find.text('840 kg'), findsOneWidget);
    await t.runAsync(() => SettingsRepo(db).setShare('plank', 0.65));
    await _settle(t);
    expect(find.text('780 kg'), findsOneWidget);
    expect(await t.runAsync(() => SettingsRepo(db).shares()), {'plank': 0.65});
  });

  testWidgets('hint shows without body weight and hides once logged', (
    t,
  ) async {
    final db = await _pump(t, const OverviewScreen());
    expect(hint, findsOneWidget);
    expect(find.text('0 kg'), findsOneWidget);
    final type = await t.runAsync(
      () => (db.select(
        db.measurementTypes,
      )..where((x) => x.isBodyWeight.equals(true))).getSingle(),
    );
    await t.runAsync(
      () => MeasurementRepo(db).record(type!.id, 80, DateTime(2026, 11, 25)),
    );
    await _settle(t);
    expect(hint, findsNothing);
    expect(find.text('840 kg'), findsOneWidget);
  });

  testWidgets('hint is not shown for weighted sets only', (t) async {
    await _pump(t, const OverviewScreen(), weighted: true);
    expect(hint, findsNothing);
    expect(find.text('1 000 kg'), findsOneWidget);
  });

  testWidgets('muscle volume screen shows the hint and the hold kg', (t) async {
    await _pump(t, const MuscleVolumeScreen());
    expect(hint, findsOneWidget);
  });

  testWidgets('muscle volume totals include the plank kg', (t) async {
    await _pump(t, const MuscleVolumeScreen(), bodyWeight: 80);
    expect(hint, findsNothing);
    expect(find.text('840 kg'), findsOneWidget);
  });

  testWidgets('exercise page share row: shown for holds, default, saves', (
    t,
  ) async {
    final db = await _pump(t, const ExerciseDetailScreen(exerciseId: 'plank'));
    expect(find.text('Body weight share'), findsOneWidget);
    expect(find.text('70 %'), findsOneWidget);
    await t.tap(find.text('70 %'));
    await _settle(t);
    await t.tap(find.text('50 %').last);
    await _settle(t);
    expect(await t.runAsync(() => SettingsRepo(db).shares()), {'plank': 0.5});
    expect(find.text('50 %'), findsOneWidget);
  });

  testWidgets('exercise page hides the share row for weighted exercises', (
    t,
  ) async {
    await _pump(t, const ExerciseDetailScreen(exerciseId: 'bench'));
    expect(find.text('Body weight share'), findsNothing);
  });
}
