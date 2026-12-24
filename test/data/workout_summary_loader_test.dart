import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/workout_repo.dart';
import 'package:record_to_fit/data/workout_summary_loader.dart';
import 'package:record_to_fit/domain/set_type.dart';

void main() {
  late AppDatabase db;
  late WorkoutRepo repo;
  late int routineId;

  setUp(() async {
    db = AppDatabase.forTesting();
    repo = WorkoutRepo(db);
    for (final (id, name, type) in [
      ('bench', 'Bench Press', SetType.weightReps),
      ('plank', 'Plank', SetType.timed),
    ]) {
      await db
          .into(db.exercises)
          .insert(
            ExercisesCompanion.insert(
              id: id,
              name: name,
              category: 'strength',
              primaryMuscles: const ['chest'],
              secondaryMuscles: const [],
              instructions: const [],
              images: const [],
              setType: type,
              isCustom: false,
            ),
          );
    }
    routineId = await RoutineRepo(db).create('Push');
  });
  tearDown(() => db.close());

  Future<int> workout(
    DateTime start,
    List<(String, SetType, double?, int?, int?, bool)> sets, {
    int? routine,
    bool finished = true,
  }) async {
    final id = await db
        .into(db.workouts)
        .insert(
          WorkoutsCompanion.insert(
            routineId: Value(routine),
            routineName: Value(routine == null ? null : 'Push'),
            startedAt: start,
            finishedAt: Value(
              finished ? start.add(const Duration(minutes: 47)) : null,
            ),
          ),
        );
    var i = 0;
    for (final (ex, type, kg, reps, secs, warm) in sets) {
      await db
          .into(db.workoutSets)
          .insert(
            WorkoutSetsCompanion.insert(
              workoutId: id,
              exerciseId: ex,
              exerciseOrder: ex == 'bench' ? 0 : 1,
              setIndex: i++,
              setType: type,
              weightKg: Value(kg),
              reps: Value(reps),
              seconds: Value(secs),
              isWarmup: Value(warm),
              completedAt: start.add(Duration(minutes: i)),
            ),
          );
    }
    return id;
  }

  const wr = SetType.weightReps;
  const timed = SetType.timed;

  test('totals, change vs the last session of the routine, records', () async {
    await workout(DateTime(2026, 12, 1, 18), [
      ('bench', wr, 60, 8, null, false),
      ('bench', wr, 60, 8, null, false),
      ('plank', timed, null, null, 60, false),
    ], routine: routineId);
    final id = await workout(DateTime(2026, 12, 4, 18), [
      ('bench', wr, 40, 10, null, true),
      ('bench', wr, 62.5, 8, null, false),
      ('bench', wr, 62.5, 7, null, false),
      ('plank', timed, null, null, 45, false),
    ], routine: routineId);

    final s = (await loadWorkoutSummary(repo, id))!;
    expect(s.title, 'Push');
    expect(s.duration, const Duration(minutes: 47));
    expect(s.workingSets, 3);
    expect(s.volumeKg, 62.5 * 15);
    expect(s.previousVolumeKg, 60 * 16);
    expect(s.volumeChangeKg, 62.5 * 15 - 960);
    expect(
      [for (final e in s.exercises) e.exercise.name],
      ['Bench Press', 'Plank'],
    );
    expect(s.exercises.first.workingSets, 2);
    expect(s.exercises.first.best!.reps, 8);
    final titles = [for (final r in s.records) '${r.exerciseName}: ${r.title}'];
    expect(titles, contains('Bench Press: Heaviest weight'));
    expect(titles, contains('Bench Press: Best est. 1RM'));
    // The plank got shorter and the bench did not beat 8 reps.
    expect(titles, isNot(contains('Plank: Longest time')));
    expect(titles, isNot(contains('Bench Press: Most reps in one set')));
  });

  test('a first session sets no records and has nothing to compare', () async {
    final id = await workout(DateTime(2026, 12, 4, 18), [
      ('bench', wr, 60, 8, null, false),
    ], routine: routineId);
    final s = (await loadWorkoutSummary(repo, id))!;
    expect(s.records, isEmpty);
    expect(s.previousVolumeKg, isNull);
    expect(s.volumeChangeKg, isNull);
  });

  test('a free workout is titled Workout; the note is trimmed', () async {
    final id = await workout(DateTime(2026, 12, 4, 18), [
      ('bench', wr, 60, 8, null, false),
    ]);
    await repo.setNote(id, '  felt strong  ');
    final s = (await loadWorkoutSummary(repo, id))!;
    expect(s.title, 'Workout');
    expect(s.note, 'felt strong');
    await repo.setNote(id, '   ');
    expect((await repo.byId(id))!.note, isNull);
  });

  test('an unfinished workout has no summary', () async {
    final id = await workout(DateTime(2026, 12, 4, 18), [
      ('bench', wr, 60, 8, null, false),
    ], finished: false);
    expect(await loadWorkoutSummary(repo, id), isNull);
  });

  test('a later workout of the routine is not "the last time"', () async {
    final id = await workout(DateTime(2026, 12, 1, 18), [
      ('bench', wr, 60, 8, null, false),
    ], routine: routineId);
    await workout(DateTime(2026, 12, 4, 18), [
      ('bench', wr, 70, 8, null, false),
    ], routine: routineId);
    final s = (await loadWorkoutSummary(repo, id))!;
    expect(s.previousVolumeKg, isNull);
  });

  test('recent records: newest first, beaten ones gone, limited', () async {
    await workout(DateTime(2026, 12, 1, 18), [
      ('bench', wr, 60, 8, null, false),
    ], routine: routineId);
    await workout(DateTime(2026, 12, 4, 18), [
      ('bench', wr, 62.5, 8, null, false),
    ], routine: routineId);
    await workout(DateTime(2026, 12, 8, 18), [
      ('bench', wr, 65, 8, null, false),
    ], routine: routineId);
    final all = await loadRecentRecords(
      repo,
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 31),
    );
    // Dec 4 beat Dec 1, but Dec 8 beat both: only Dec 8 still stands.
    expect(all.map((e) => e.$1).toSet(), {DateTime(2026, 12, 8, 18)});
    expect(all.map((e) => e.$2.title), contains('Heaviest weight'));
    final one = await loadRecentRecords(
      repo,
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 31),
      limit: 1,
    );
    expect(one, hasLength(1));
    expect(
      await loadRecentRecords(repo, DateTime(2026, 12, 9), DateTime(2027)),
      isEmpty,
    );
  });
}
