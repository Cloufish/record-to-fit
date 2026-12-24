import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/units.dart';
import 'package:record_to_fit/ui/workout/workout_detail_screen.dart';
import 'package:record_to_fit/ui/workout/workout_summary_screen.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.forTesting();
    await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: 'bench',
            name: 'Bench Press',
            category: 'strength',
            primaryMuscles: const ['chest'],
            secondaryMuscles: const [],
            instructions: const [],
            images: const [],
            setType: SetType.weightReps,
            isCustom: false,
          ),
        );
  });

  Future<int> workout(int routine, DateTime start, double kg) async {
    final id = await db
        .into(db.workouts)
        .insert(
          WorkoutsCompanion.insert(
            routineId: Value(routine),
            routineName: const Value('Push'),
            startedAt: start,
            finishedAt: Value(start.add(const Duration(minutes: 52))),
          ),
        );
    for (var i = 0; i < 2; i++) {
      await db
          .into(db.workoutSets)
          .insert(
            WorkoutSetsCompanion.insert(
              workoutId: id,
              exerciseId: 'bench',
              exerciseOrder: 0,
              setIndex: i,
              setType: SetType.weightReps,
              weightKg: Value(kg),
              reps: const Value(8),
              completedAt: start.add(Duration(minutes: i + 1)),
            ),
          );
    }
    return id;
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 8; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await t.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('shows totals, the change, records; saves the note', (t) async {
    late int id;
    await t.runAsync(() async {
      final routine = await RoutineRepo(db).create('Push');
      await workout(routine, DateTime(2026, 12, 1, 18), 60);
      id = await workout(routine, DateTime(2026, 12, 4, 18), 65);
    });
    await t.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => Navigator.of(c).push(
                MaterialPageRoute<void>(
                  builder: (_) => WorkoutSummaryScreen(workoutId: id),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await settle(t);

    expect(find.text('Push'), findsOneWidget);
    expect(find.text('52'), findsOneWidget);
    expect(find.text('min'), findsOneWidget);
    expect(find.text('1 040'), findsOneWidget);
    expect(find.text('+80 kg vs last time'), findsOneWidget);
    expect(find.byKey(const Key('summary-records')), findsOneWidget);
    expect(find.textContaining('Heaviest weight: 65 kg × 8'), findsOneWidget);
    expect(find.text('Best: 65 kg × 8'), findsOneWidget);

    await t.enterText(find.byKey(const Key('summary-note')), ' Felt strong ');
    await t.tap(find.byKey(const Key('summary-done')));
    await settle(t);
    expect(find.text('open'), findsOneWidget);
    final w = await t.runAsync(
      () => (db.select(db.workouts)..where((w) => w.id.equals(id))).getSingle(),
    );
    expect(w!.note, 'Felt strong');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  });

  testWidgets('history: edit the note, then open the summary', (t) async {
    late int id;
    await t.runAsync(() async {
      final routine = await RoutineRepo(db).create('Push');
      id = await workout(routine, DateTime(2026, 12, 4, 18), 60);
    });
    await t.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(home: WorkoutDetailScreen(workoutId: id)),
      ),
    );
    await settle(t);
    expect(find.text('Add a note'), findsOneWidget);
    await t.tap(find.byKey(const Key('workout-note')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('workout-note-field')), 'Left knee');
    await t.tap(find.byKey(const Key('workout-note-save')));
    await settle(t);
    await t.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('workout-note')),
        matching: find.text('Left knee'),
      ),
      findsOneWidget,
    );

    await t.tap(find.byKey(const Key('open-summary')));
    await settle(t);
    expect(find.text('Summary'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    final note = t.widget<TextField>(find.byKey(const Key('summary-note')));
    expect(note.controller!.text, 'Left knee');

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  });

  test('duration and change texts', () {
    expect(summaryDuration(const Duration(minutes: 47)), ('47', 'min'));
    expect(summaryDuration(const Duration(minutes: 72)), ('1:12', 'h'));
    expect(volumeChangeText(null, WeightUnit.kg), isNull);
    expect(volumeChangeText(0.2, WeightUnit.kg), 'Same volume as last time');
    expect(volumeChangeText(-120, WeightUnit.kg), '−120 kg vs last time');
    expect(volumeChangeText(1500, WeightUnit.kg), '+1 500 kg vs last time');
    db.close();
  });
}
