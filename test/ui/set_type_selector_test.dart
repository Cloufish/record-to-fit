import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/measurement_repo.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/library/exercise_progress_chart.dart';
import 'package:record_to_fit/ui/library/exercise_records_card.dart';
import 'package:record_to_fit/ui/workout/history_screen.dart';
import 'package:record_to_fit/ui/workout/workout_detail_screen.dart';

final _now = DateTime(2026, 11, 29, 12);

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await t.pump();
  }
}

/// A plank logged as a 45 s hold and, another day, as 20 reps; a push-up day
/// of 10 reps; body weight 80 kg.
Future<(AppDatabase, int)> _seed() async {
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
  await ex('pushup', 'Push-up', SetType.bodyweightReps);
  Future<int> workout(
    DateTime start,
    String exercise,
    SetType type, {
    int? reps,
    int? seconds,
  }) async {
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
            exerciseId: exercise,
            exerciseOrder: 0,
            setIndex: 0,
            setType: type,
            reps: Value(reps),
            seconds: Value(seconds),
            completedAt: start.add(const Duration(minutes: 5)),
          ),
        );
    return w;
  }

  await workout(DateTime(2026, 11, 20, 9), 'plank', SetType.timed, seconds: 45);
  await workout(
    DateTime(2026, 11, 22, 9),
    'plank',
    SetType.bodyweightReps,
    reps: 20,
  );
  final pushUps = await workout(
    DateTime(2026, 11, 24, 9),
    'pushup',
    SetType.bodyweightReps,
    reps: 10,
  );
  final type = await (db.select(
    db.measurementTypes,
  )..where((t) => t.isBodyWeight.equals(true))).getSingle();
  await MeasurementRepo(db).record(type.id, 80, DateTime(2026, 11, 1));
  return (db, pushUps);
}

Future<int> _pump(
  WidgetTester t,
  Widget Function(int pushUpWorkout) home,
) async {
  t.view.physicalSize = const Size(800, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final (db, pushUps) = (await t.runAsync(_seed))!;
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        appDocsDirProvider.overrideWithValue(Directory.systemTemp),
        workoutClockProvider.overrideWithValue(() => _now),
      ],
      child: MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: home(pushUps))),
      ),
    ),
  );
  await _settle(t);
  addTearDown(() async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  });
  return pushUps;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('a mixed plank offers a set type chip row; the choice switches '
      'metrics and records without mixing seconds and reps', (t) async {
    await _pump(
      t,
      (_) => const Column(
        children: [
          ExerciseProgressChart(exerciseId: 'plank', setType: SetType.timed),
          ExerciseRecordsCard(exerciseId: 'plank', setType: SetType.timed),
        ],
      ),
    );
    final timedChip = find.byKey(const ValueKey('set-type-timed'));
    final repsChip = find.byKey(const ValueKey('set-type-bodyweightReps'));
    expect(timedChip, findsOneWidget);
    expect(repsChip, findsOneWidget);
    // Defaults to the exercise's own type.
    expect(t.widget<ChoiceChip>(timedChip).selected, isTrue);
    expect(find.text('Longest time'), findsWidgets);
    expect(find.text('Most reps'), findsNothing);
    expect(find.text('45 s'), findsWidgets);

    await t.tap(repsChip);
    await _settle(t);
    expect(t.widget<ChoiceChip>(repsChip).selected, isTrue);
    expect(find.text('Most reps'), findsWidgets);
    expect(find.text('Longest time'), findsNothing);
    expect(find.text('20 reps'), findsWidgets);
    expect(find.text('45 s'), findsNothing);
  });

  testWidgets('a single set type shows no chip row', (t) async {
    await _pump(
      t,
      (_) => const ExerciseProgressChart(
        exerciseId: 'pushup',
        setType: SetType.bodyweightReps,
      ),
    );
    expect(find.byType(ChoiceChip), findsWidgets); // metric chips
    expect(find.byKey(const ValueKey('set-type-bodyweightReps')), findsNothing);
  });

  testWidgets('workout detail and History show the load total', (t) async {
    await _pump(
      t,
      (id) => SizedBox(height: 600, child: WorkoutDetailScreen(workoutId: id)),
    );
    // 0.65 x 80 kg x 10 reps.
    expect(find.textContaining('520 kg'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('History rows show the load total', (t) async {
    await _pump(t, (_) => const SizedBox(height: 800, child: HistoryScreen()));
    expect(find.textContaining('520 kg'), findsOneWidget);
    // Plank by reps: 0.7 default share x 80 kg x 20; by hold: x 45 s / 3.
    expect(find.textContaining('1 120 kg'), findsOneWidget);
    expect(find.textContaining('840 kg'), findsOneWidget);
  });
}
