import 'package:drift/drift.dart';

import '../domain/plan.dart';
import 'db.dart';

class WorkoutRepo {
  WorkoutRepo(this._db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  /// Starts a workout, snapshotting the routine name.
  Future<int> start({int? routineId}) async {
    String? name;
    if (routineId != null) {
      final r = await (_db.select(
        _db.routines,
      )..where((r) => r.id.equals(routineId))).getSingleOrNull();
      name = r?.name;
    }
    return _db
        .into(_db.workouts)
        .insert(
          WorkoutsCompanion.insert(
            startedAt: _now(),
            routineId: Value(routineId),
            routineName: Value(name),
          ),
        );
  }

  Future<Workout?> unfinished() =>
      (_db.select(_db.workouts)
            ..where((w) => w.finishedAt.isNull())
            ..orderBy([(w) => OrderingTerm.desc(w.startedAt)])
            ..limit(1))
          .getSingleOrNull();

  Future<int> logSet(WorkoutSetsCompanion c) =>
      _db.into(_db.workoutSets).insert(c);

  Future<void> updateSet(WorkoutSetsCompanion c) => (_db.update(
    _db.workoutSets,
  )..where((s) => s.id.equals(c.id.value))).write(c);

  Future<void> deleteSet(int id) =>
      (_db.delete(_db.workoutSets)..where((s) => s.id.equals(id))).go();

  /// Deletes a set and renumbers the exercise's remaining sets 0..n-1 in one
  /// transaction, so a crash cannot leave gaps or duplicates.
  Future<void> deleteSetAndRenumber(
    int workoutId,
    String exerciseId,
    int setId,
  ) => _db.transaction(() async {
    final gone = await (_db.select(
      _db.workoutSets,
    )..where((s) => s.id.equals(setId))).getSingleOrNull();
    if (gone == null) return;
    await deleteSet(setId);
    final rest =
        await (_db.select(_db.workoutSets)
              ..where(
                (s) =>
                    s.workoutId.equals(workoutId) &
                    s.exerciseId.equals(exerciseId) &
                    s.exerciseOrder.equals(gone.exerciseOrder),
              )
              ..orderBy([(s) => OrderingTerm.asc(s.setIndex)]))
            .get();
    for (var i = 0; i < rest.length; i++) {
      if (rest[i].setIndex != i) {
        await updateSet(
          WorkoutSetsCompanion(id: Value(rest[i].id), setIndex: Value(i)),
        );
      }
    }
  });

  Future<void> finish(int workoutId) =>
      (_db.update(_db.workouts)..where((w) => w.id.equals(workoutId))).write(
        WorkoutsCompanion(finishedAt: Value(_now())),
      );

  Future<Workout?> byId(int workoutId) => (_db.select(
    _db.workouts,
  )..where((w) => w.id.equals(workoutId))).getSingleOrNull();

  /// Saves the workout's note; blank text clears it.
  Future<void> setNote(int workoutId, String? note) {
    final text = note?.trim();
    return (_db.update(
      _db.workouts,
    )..where((w) => w.id.equals(workoutId))).write(
      WorkoutsCompanion(note: Value((text?.isEmpty ?? true) ? null : text)),
    );
  }

  /// The latest finished workout of [routineId] that started before
  /// [before], other than [excludeWorkoutId].
  Future<Workout?> previousOfRoutine(
    int routineId, {
    required DateTime before,
    required int excludeWorkoutId,
  }) =>
      (_db.select(_db.workouts)
            ..where(
              (w) =>
                  w.routineId.equals(routineId) &
                  w.finishedAt.isNotNull() &
                  w.startedAt.isSmallerThanValue(before) &
                  w.id.equals(excludeWorkoutId).not(),
            )
            ..orderBy([(w) => OrderingTerm.desc(w.startedAt)])
            ..limit(1))
          .getSingleOrNull();

  /// Moves the workout (start, finish and every set) to the calendar day of
  /// [day], keeping times of day, so history and volume stay consistent.
  Future<void> moveWorkout(int workoutId, DateTime day) => _db.transaction(
    () async {
      final w = await (_db.select(
        _db.workouts,
      )..where((w) => w.id.equals(workoutId))).getSingle();
      final s = w.startedAt;
      final newStart = DateTime(
        day.year,
        day.month,
        day.day,
        s.hour,
        s.minute,
        s.second,
      );
      final delta = newStart.difference(s);
      if (delta == Duration.zero) return;
      await (_db.update(
        _db.workouts,
      )..where((x) => x.id.equals(workoutId))).write(
        WorkoutsCompanion(
          startedAt: Value(newStart),
          finishedAt: Value(w.finishedAt?.add(delta)),
        ),
      );
      for (final set in await setsFor(workoutId)) {
        await (_db.update(
          _db.workoutSets,
        )..where((x) => x.id.equals(set.id))).write(
          WorkoutSetsCompanion(completedAt: Value(set.completedAt.add(delta))),
        );
      }
    },
  );

  /// Deletes the workout; its sets cascade.
  Future<void> discard(int workoutId) =>
      (_db.delete(_db.workouts)..where((w) => w.id.equals(workoutId))).go();

  Stream<List<Workout>> watchHistory() =>
      (_db.select(_db.workouts)
            ..where((w) => w.finishedAt.isNotNull())
            ..orderBy([(w) => OrderingTerm.desc(w.startedAt)]))
          .watch();

  Future<List<WorkoutSet>> setsFor(int workoutId) =>
      (_db.select(_db.workoutSets)
            ..where((s) => s.workoutId.equals(workoutId))
            ..orderBy([
              (s) => OrderingTerm.asc(s.exerciseOrder),
              (s) => OrderingTerm.asc(s.setIndex),
            ]))
          .get();

  /// Sets of [exerciseId] from the most recent finished workout containing it.
  Future<List<WorkoutSet>> lastSessionSets(
    String exerciseId, {
    int? excludeWorkoutId,
  }) async {
    final q =
        _db.select(_db.workouts).join([
            innerJoin(
              _db.workoutSets,
              _db.workoutSets.workoutId.equalsExp(_db.workouts.id),
            ),
          ])
          ..where(
            _db.workouts.finishedAt.isNotNull() &
                _db.workoutSets.exerciseId.equals(exerciseId),
          )
          ..orderBy([OrderingTerm.desc(_db.workouts.startedAt)])
          ..limit(1);
    if (excludeWorkoutId != null) {
      q.where(_db.workouts.id.equals(excludeWorkoutId).not());
    }
    final row = await q.getSingleOrNull();
    if (row == null) return [];
    final wid = row.readTable(_db.workouts).id;
    return (_db.select(_db.workoutSets)
          ..where(
            (s) => s.workoutId.equals(wid) & s.exerciseId.equals(exerciseId),
          )
          ..orderBy([(s) => OrderingTerm.asc(s.setIndex)]))
        .get();
  }

  /// Distinct workouts started at or after [since] that contain at least one
  /// non-warm-up set, per exercise id.
  Future<Map<String, int>> usageCounts({required DateTime since}) =>
      _usageQuery(since).get().then(_usageFrom);

  Stream<Map<String, int>> watchUsageCounts({required DateTime since}) =>
      _usageQuery(since).watch().map(_usageFrom);

  JoinedSelectStatement<HasResultSet, dynamic> _usageQuery(DateTime since) {
    final workoutCount = _db.workouts.id.count(distinct: true);
    return _db.selectOnly(_db.workoutSets).join([
        innerJoin(
          _db.workouts,
          _db.workouts.id.equalsExp(_db.workoutSets.workoutId),
        ),
      ])
      ..addColumns([_db.workoutSets.exerciseId, workoutCount])
      ..where(
        _db.workoutSets.isWarmup.equals(false) &
            _db.workouts.startedAt.isBiggerOrEqualValue(since),
      )
      ..groupBy([_db.workoutSets.exerciseId]);
  }

  Map<String, int> _usageFrom(List<TypedResult> rows) {
    final workoutCount = _db.workouts.id.count(distinct: true);
    return {
      for (final r in rows)
        r.read(_db.workoutSets.exerciseId)!: r.read(workoutCount)!,
    };
  }

  /// Finished sessions that include [exerciseId], ascending by start time.
  Future<List<(DateTime, List<WorkoutSet>)>> sessionsForExercise(
    String exerciseId,
  ) async {
    final q =
        _db.select(_db.workoutSets).join([
            innerJoin(
              _db.workouts,
              _db.workouts.id.equalsExp(_db.workoutSets.workoutId),
            ),
          ])
          ..where(
            _db.workouts.finishedAt.isNotNull() &
                _db.workoutSets.exerciseId.equals(exerciseId),
          )
          ..orderBy([
            OrderingTerm.asc(_db.workouts.startedAt),
            OrderingTerm.asc(_db.workouts.id),
            OrderingTerm.asc(_db.workoutSets.setIndex),
          ]);
    final byWorkout = <int, (DateTime, List<WorkoutSet>)>{};
    for (final row in await q.get()) {
      final w = row.readTable(_db.workouts);
      byWorkout
          .putIfAbsent(w.id, () => (w.startedAt, <WorkoutSet>[]))
          .$2
          .add(row.readTable(_db.workoutSets));
    }
    return byWorkout.values.toList();
  }

  /// Workouts that started on local date [day], oldest first.
  Future<List<Workout>> workoutsOn(DateTime day) {
    final from = dayOf(day);
    return (_db.select(_db.workouts)
          ..where(
            (w) =>
                w.startedAt.isBiggerOrEqualValue(from) &
                w.startedAt.isSmallerThanValue(addDays(from, 1)),
          )
          ..orderBy([(w) => OrderingTerm.asc(w.startedAt)]))
        .get();
  }

  /// Workouts started in [from]..[to] inclusive with >= 1 non-warm-up set,
  /// oldest first. [excludeWorkoutId] leaves one workout out.
  Future<List<Workout>> _trainedWorkouts(
    DateTime from,
    DateTime to, {
    int? excludeWorkoutId,
  }) async {
    final start = dayOf(from);
    final end = addDays(dayOf(to), 1);
    final workouts =
        await (_db.select(_db.workouts)
              ..where(
                (w) =>
                    w.startedAt.isBiggerOrEqualValue(start) &
                    w.startedAt.isSmallerThanValue(end),
              )
              ..orderBy([(w) => OrderingTerm.asc(w.startedAt)]))
            .get();
    final ids = [
      for (final w in workouts)
        if (w.id != excludeWorkoutId) w.id,
    ];
    if (ids.isEmpty) return const [];
    final q = _db.selectOnly(_db.workoutSets, distinct: true)
      ..addColumns([_db.workoutSets.workoutId])
      ..where(
        _db.workoutSets.workoutId.isIn(ids) &
            _db.workoutSets.isWarmup.equals(false),
      );
    final trained = {
      for (final row in await q.get()) row.read(_db.workoutSets.workoutId)!,
    };
    return [
      for (final w in workouts)
        if (w.id != excludeWorkoutId && trained.contains(w.id)) w,
    ];
  }

  /// Number of "trained" workouts (>= 1 non-warm-up set) per local start date
  /// in [from]..[to] inclusive. Keys are local midnights. In-progress workouts
  /// count. [excludeWorkoutId] leaves one workout out.
  Future<Map<DateTime, int>> trainedDayCounts(
    DateTime from,
    DateTime to, {
    int? excludeWorkoutId,
  }) async {
    final out = <DateTime, int>{};
    for (final w in await _trainedWorkouts(
      from,
      to,
      excludeWorkoutId: excludeWorkoutId,
    )) {
      final k = dayOf(w.startedAt);
      out[k] = (out[k] ?? 0) + 1;
    }
    return out;
  }

  /// Routine id of the first trained workout on each local date in
  /// [from]..[to]; null for a day whose first workout had no routine.
  Future<Map<DateTime, int?>> trainedDayRoutineIds(
    DateTime from,
    DateTime to,
  ) async {
    final out = <DateTime, int?>{};
    for (final w in await _trainedWorkouts(from, to)) {
      out.putIfAbsent(dayOf(w.startedAt), () => w.routineId);
    }
    return out;
  }

  /// Working (non-warm-up) sets of finished workouts started in [from, to),
  /// per local start date.
  Future<Map<DateTime, int>> workingSetsPerDay(
    DateTime from,
    DateTime to,
  ) async {
    final count = _db.workoutSets.id.count();
    final q =
        _db.selectOnly(_db.workoutSets).join([
            innerJoin(
              _db.workouts,
              _db.workouts.id.equalsExp(_db.workoutSets.workoutId),
            ),
          ])
          ..addColumns([_db.workouts.startedAt, count])
          ..where(
            _db.workoutSets.isWarmup.equals(false) &
                _db.workouts.finishedAt.isNotNull() &
                _db.workouts.startedAt.isBiggerOrEqualValue(from) &
                _db.workouts.startedAt.isSmallerThanValue(to),
          )
          ..groupBy([_db.workouts.id]);
    final out = <DateTime, int>{};
    for (final row in await q.get()) {
      final day = dayOf(row.read(_db.workouts.startedAt)!);
      out[day] = (out[day] ?? 0) + row.read(count)!;
    }
    return out;
  }

  /// Start of the first finished workout, or null when there is none.
  Future<DateTime?> firstFinishedWorkoutAt() async {
    final first = _db.workouts.startedAt.min();
    final row =
        await (_db.selectOnly(_db.workouts)
              ..addColumns([first])
              ..where(_db.workouts.finishedAt.isNotNull()))
            .getSingle();
    return row.read(first);
  }

  /// Finished workouts started in [from, to), oldest first.
  Future<List<Workout>> finishedWorkoutsBetween(DateTime from, DateTime to) =>
      (_db.select(_db.workouts)
            ..where(
              (w) =>
                  w.finishedAt.isNotNull() &
                  w.startedAt.isBiggerOrEqualValue(from) &
                  w.startedAt.isSmallerThanValue(to),
            )
            ..orderBy([(w) => OrderingTerm.asc(w.startedAt)]))
          .get();

  /// Sets of [workoutId] with their exercises, in workout order.
  Future<List<(WorkoutSet, Exercise)>> setsWithExercisesFor(
    int workoutId,
  ) async {
    final sets = await setsFor(workoutId);
    final ids = {for (final s in sets) s.exerciseId};
    if (ids.isEmpty) return const [];
    final exercises = {
      for (final e in await (_db.select(
        _db.exercises,
      )..where((e) => e.id.isIn(ids))).get())
        e.id: e,
    };
    return [
      for (final s in sets)
        if (exercises[s.exerciseId] case final e?) (s, e),
    ];
  }

  /// Every set with its exercise, oldest first. Unlike [setsBetween] each
  /// exercise row (and its JSON columns) is decoded once, not once per set.
  Future<List<(WorkoutSet, Exercise)>> allSetsWithExercises() async {
    final sets = await (_db.select(
      _db.workoutSets,
    )..orderBy([(s) => OrderingTerm.asc(s.completedAt)])).get();
    final ids = {for (final s in sets) s.exerciseId};
    if (ids.isEmpty) return const [];
    final exercises = {
      for (final e in await (_db.select(
        _db.exercises,
      )..where((e) => e.id.isIn(ids))).get())
        e.id: e,
    };
    return [
      for (final s in sets)
        if (exercises[s.exerciseId] case final e?) (s, e),
    ];
  }

  /// Sets completed in [from, to), with their exercises.
  Future<List<(WorkoutSet, Exercise)>> setsBetween(
    DateTime from,
    DateTime to,
  ) async {
    final q =
        _db.select(_db.workoutSets).join([
            innerJoin(
              _db.exercises,
              _db.exercises.id.equalsExp(_db.workoutSets.exerciseId),
            ),
          ])
          ..where(
            _db.workoutSets.completedAt.isBiggerOrEqualValue(from) &
                _db.workoutSets.completedAt.isSmallerThanValue(to),
          )
          ..orderBy([OrderingTerm.asc(_db.workoutSets.completedAt)]);
    return [
      for (final row in await q.get())
        (row.readTable(_db.workoutSets), row.readTable(_db.exercises)),
    ];
  }
}
