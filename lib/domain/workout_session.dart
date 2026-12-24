import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auto_backup.dart';
import '../data/db.dart';
import '../data/estimate_service.dart' show expandedBaseSeconds;
import '../data/providers.dart';
import '../platform/reminder_scheduler.dart';
import 'prefill.dart';
import 'routine_expansion.dart';
import 'set_type.dart';

const _defaultPlannedSets = 3;
const _defaultRestSeconds = 90;

class SessionExercise {
  const SessionExercise({
    required this.exercise,
    required this.order,
    required this.plannedSets,
    required this.restSeconds,
    this.target,
    this.typeOverride,
    this.group,
    this.done = const [],
  });

  final Exercise exercise;
  final int order;
  final int plannedSets;
  final int restSeconds;

  /// Routine target for this exercise, used for prefill (null if ad hoc).
  final RoutineExercise? target;

  /// How this exercise is logged in this workout when it differs from the
  /// exercise's own type (seeded from the routine line, changed by the
  /// Reps | Seconds toggle). Never written back to the routine or exercise.
  final SetType? typeOverride;

  /// The linked routine this exercise came from (a block's name), if any.
  final String? group;

  /// The set type new sets of this exercise are logged with.
  SetType get type => typeOverride ?? exercise.setType;

  /// Every set logged so far, warm-ups included, in completion order.
  final List<WorkoutSet> done;

  int get workingSetsDone => done.where((s) => !s.isWarmup).length;
  bool get isFinished => workingSetsDone >= plannedSets;

  SessionExercise copyWith({int? plannedSets, List<WorkoutSet>? done}) =>
      SessionExercise(
        exercise: exercise,
        order: order,
        plannedSets: plannedSets ?? this.plannedSets,
        restSeconds: restSeconds,
        target: target,
        typeOverride: typeOverride,
        group: group,
        done: done ?? this.done,
      );

  SessionExercise withType(SetType t) => SessionExercise(
    exercise: exercise,
    order: order,
    plannedSets: plannedSets,
    restSeconds: restSeconds,
    target: target,
    typeOverride: t,
    group: group,
    done: done,
  );
}

class WorkoutSessionState {
  const WorkoutSessionState({
    this.workoutId,
    this.routineId,
    this.startedAt,
    this.exercises = const [],
    this.currentOrder = 0,
  });

  /// Null until a workout has been started or resumed.
  final int? workoutId;

  /// The routine this workout was started from, if any.
  final int? routineId;

  /// When the workout began (stored), for the workout clock.
  final DateTime? startedAt;
  final List<SessionExercise> exercises;
  final int currentOrder;

  SessionExercise? get current =>
      currentOrder < exercises.length ? exercises[currentOrder] : null;

  /// Number of working sets already done on the current exercise.
  int get currentSetIndex => current?.workingSetsDone ?? 0;

  /// Whether at least one non-warm-up set has been logged.
  bool get hasWorkingSets => exercises.any((e) => e.workingSetsDone > 0);

  /// The most recently logged set (highest id) and its exercise, if any.
  (SessionExercise, WorkoutSet)? get lastLoggedSet {
    (SessionExercise, WorkoutSet)? last;
    for (final e in exercises) {
      for (final s in e.done) {
        if (last == null || s.id > last.$2.id) last = (e, s);
      }
    }
    return last;
  }

  WorkoutSessionState copyWith({
    List<SessionExercise>? exercises,
    int? currentOrder,
  }) => WorkoutSessionState(
    workoutId: workoutId,
    routineId: routineId,
    startedAt: startedAt,
    exercises: exercises ?? this.exercises,
    currentOrder: currentOrder ?? this.currentOrder,
  );
}

/// The unfinished exercise after the current one, wrapping around; null when
/// no other exercise is unfinished. The one rule for both advancing the
/// session and the queue strip's "Next".
int? nextUnfinishedAfter(WorkoutSessionState s) {
  final list = s.exercises;
  for (var step = 1; step < list.length; step++) {
    final i = (s.currentOrder + step) % list.length;
    if (!list[i].isFinished) return i;
  }
  return null;
}

final workoutSessionProvider =
    NotifierProvider<WorkoutSession, WorkoutSessionState>(WorkoutSession.new);

class WorkoutSession extends Notifier<WorkoutSessionState> {
  @override
  WorkoutSessionState build() => const WorkoutSessionState();

  Future<void> startFromRoutine(int id) async {
    final routine = await ref.read(routineRepoProvider).get(id);
    final expanded = expandRoutine(routine);
    final workoutId = await ref.read(workoutRepoProvider).start(routineId: id);
    requestReminderRebuild(ref);
    await _snapshotEstimate(workoutId, expanded);
    // Best effort: without the snapshot, resume falls back to the routine.
    try {
      await ref
          .read(settingsRepoProvider)
          .setExpansion(workoutId, encodeExpansion(expanded));
    } on Object {
      // Starting the workout matters more than the snapshot.
    }
    state = WorkoutSessionState(
      workoutId: workoutId,
      routineId: id,
      startedAt: await _startedAt(workoutId),
      exercises: [
        for (var i = 0; i < expanded.length; i++)
          await _fromExpanded(expanded[i], id, i),
      ],
    );
  }

  Future<void> startEmpty() async {
    final workoutId = await ref.read(workoutRepoProvider).start();
    requestReminderRebuild(ref);
    state = WorkoutSessionState(
      workoutId: workoutId,
      startedAt: await _startedAt(workoutId),
    );
  }

  /// Rebuilds the session from the database after an app restart.
  Future<void> resume(int workoutId) async {
    final db = ref.read(databaseProvider);
    final workout = await (db.select(
      db.workouts,
    )..where((w) => w.id.equals(workoutId))).getSingle();
    final sets = await ref.read(workoutRepoProvider).setsFor(workoutId);

    final exercises = <SessionExercise>[];
    final used = <int>{};
    final routineId = workout.routineId;
    void addSeeded(SessionExercise base) {
      final done = [
        for (final s in sets)
          if (s.exerciseOrder == base.order && s.exerciseId == base.exercise.id)
            s,
      ];
      used.addAll(done.map((s) => s.id));
      var seeded = base.copyWith(done: done);
      // A toggle made earlier in this workout survives a restart through
      // the sets it logged.
      final lastType = done.lastOrNull?.setType;
      if (lastType != null && lastType != seeded.type) {
        seeded = seeded.withType(lastType);
      }
      exercises.add(seeded);
    }

    if (routineId != null) {
      // The list the workout started with, so editing a linked routine
      // mid-workout cannot shift the logged sets. Workouts from before the
      // snapshot existed fall back to the routine's current lines.
      final snapshot = decodeExpansion(
        await ref.read(settingsRepoProvider).expansionFor(workoutId),
      );
      if (snapshot != null) {
        for (var i = 0; i < snapshot.length; i++) {
          addSeeded(await _fromExpanded(snapshot[i], routineId, i));
        }
      } else {
        final routine = await ref.read(routineRepoProvider).get(routineId);
        for (var i = 0; i < routine.items.length; i++) {
          addSeeded(_fromItem(routine.items[i].$1, routine.items[i].$2, i));
        }
      }
    }
    // Exercises added ad hoc during the workout, in their logged order.
    final extras = <(int, String), List<WorkoutSet>>{};
    for (final s in sets.where((s) => !used.contains(s.id))) {
      extras.putIfAbsent((s.exerciseOrder, s.exerciseId), () => []).add(s);
    }
    for (final entry in extras.entries) {
      final done = entry.value;
      final working = done.where((s) => !s.isWarmup).length;
      exercises.add(
        SessionExercise(
          exercise: await _exercise(entry.key.$2),
          order: exercises.length,
          plannedSets: working > _defaultPlannedSets
              ? working
              : _defaultPlannedSets,
          restSeconds: _defaultRestSeconds,
          done: done,
        ),
      );
    }

    final first = exercises.indexWhere((e) => !e.isFinished);
    state = WorkoutSessionState(
      workoutId: workoutId,
      routineId: workout.routineId,
      startedAt: workout.startedAt,
      exercises: exercises,
      currentOrder: first < 0 ? 0 : first,
    );
  }

  Future<Duration>? _inFlight;

  /// Persists the set immediately and returns the rest to run afterwards.
  ///
  /// Re-entrancy safe: a call made while another is pending shares its result
  /// instead of logging a duplicate set (double-tap protection).
  Future<Duration> completeSet(SetValues v, {bool warmup = false}) {
    final pending = _inFlight;
    if (pending != null) return pending;
    final f = _completeSet(v, warmup: warmup);
    _inFlight = f;
    return f.whenComplete(() => _inFlight = null);
  }

  Future<Duration> _completeSet(SetValues v, {bool warmup = false}) async {
    final workoutId = state.workoutId;
    final cur = state.current;
    if (workoutId == null || cur == null) {
      throw StateError('No active exercise to log a set for');
    }
    final repo = ref.read(workoutRepoProvider);
    final completedAt = ref.read(workoutClockProvider)();
    final setIndex = cur.done.length;
    final id = await repo.logSet(
      WorkoutSetsCompanion.insert(
        workoutId: workoutId,
        exerciseId: cur.exercise.id,
        exerciseOrder: cur.order,
        setIndex: setIndex,
        setType: cur.type,
        weightKg: Value(v.weightKg),
        reps: Value(v.reps),
        seconds: Value(v.seconds),
        rpe: Value(v.rpe),
        isWarmup: Value(warmup),
        completedAt: completedAt,
      ),
    );
    final row = WorkoutSet(
      id: id,
      workoutId: workoutId,
      exerciseId: cur.exercise.id,
      exerciseOrder: cur.order,
      setIndex: setIndex,
      setType: cur.type,
      weightKg: v.weightKg,
      reps: v.reps,
      seconds: v.seconds,
      rpe: v.rpe,
      isWarmup: warmup,
      completedAt: completedAt,
    );
    final updated = cur.copyWith(done: [...cur.done, row]);
    final list = [...state.exercises]..[cur.order] = updated;
    state = state.copyWith(
      exercises: list,
      currentOrder: !warmup && updated.isFinished
          ? nextUnfinishedAfter(
                  state.copyWith(exercises: list, currentOrder: cur.order),
                ) ??
                cur.order
          : cur.order,
    );
    return Duration(seconds: cur.restSeconds);
  }

  /// Deletes the most recently logged set and moves back to its exercise.
  /// False when nothing has been logged.
  Future<bool> undoLastSet() async {
    final pending = _inFlight;
    if (pending != null) {
      try {
        await pending;
      } catch (_) {
        // A failed log has nothing to undo; carry on with what is saved.
      }
    }
    final last = state.lastLoggedSet;
    if (last == null) return false;
    final (ex, set) = last;
    await ref.read(workoutRepoProvider).deleteSet(set.id);
    final updated = ex.copyWith(
      done: [
        for (final s in ex.done)
          if (s.id != set.id) s,
      ],
    );
    final list = [...state.exercises]..[ex.order] = updated;
    state = state.copyWith(exercises: list, currentOrder: ex.order);
    // A workout with no working sets no longer counts as trained.
    requestReminderRebuild(ref);
    return true;
  }

  /// Waits for a set still being logged, so edits never act on stale state.
  Future<void> _settleInFlight() async {
    final pending = _inFlight;
    if (pending == null) return;
    try {
      await pending;
    } catch (_) {
      // A failed log has nothing to wait for.
    }
  }

  /// Saves new values (and warm-up flag) for an already logged set and
  /// refreshes its exercise. A warm-up toggle can finish or unfinish the
  /// current exercise, so the position is re-evaluated.
  Future<void> updateLoggedSet(
    WorkoutSet set,
    SetValues v, {
    required bool warmup,
  }) async {
    await _settleInFlight();
    await ref
        .read(workoutRepoProvider)
        .updateSet(
          WorkoutSetsCompanion(
            id: Value(set.id),
            weightKg: Value(v.weightKg),
            reps: Value(v.reps),
            seconds: Value(v.seconds),
            rpe: Value(v.rpe),
            isWarmup: Value(warmup),
          ),
        );
    await _reloadExercise(set.exerciseOrder);
    if (warmup != set.isWarmup) {
      _reposition(set.exerciseOrder);
      // A warm-up toggle changes whether the day counts as trained.
      requestReminderRebuild(ref);
    }
  }

  /// Deletes a logged set and closes the gap in its exercise's set order
  /// (atomically), then refreshes it.
  Future<void> deleteLoggedSet(WorkoutSet set) async {
    await _settleInFlight();
    await ref
        .read(workoutRepoProvider)
        .deleteSetAndRenumber(set.workoutId, set.exerciseId, set.id);
    await _reloadExercise(set.exerciseOrder);
    _reposition(set.exerciseOrder);
    requestReminderRebuild(ref);
  }

  /// After an edit: an unfinished current exercise stays current; a current
  /// exercise that became finished advances like after a logged set.
  void _reposition(int order) {
    if (order != state.currentOrder) return;
    final cur = state.current;
    if (cur == null || !cur.isFinished) return;
    state = state.copyWith(
      currentOrder: nextUnfinishedAfter(state) ?? state.currentOrder,
    );
  }

  Future<void> _reloadExercise(int order) async {
    final workoutId = state.workoutId;
    if (workoutId == null || order >= state.exercises.length) return;
    final ex = state.exercises[order];
    final sets = await ref.read(workoutRepoProvider).setsFor(workoutId);
    final done = [
      for (final s in sets)
        if (s.exerciseOrder == order && s.exerciseId == ex.exercise.id) s,
    ];
    final list = [...state.exercises]..[order] = ex.copyWith(done: done);
    state = state.copyWith(exercises: list);
  }

  /// Logs the current exercise as [type] for the rest of this workout.
  /// Sets already logged keep their stored type; the routine is untouched.
  void setCurrentType(SetType type) {
    final cur = state.current;
    if (cur == null || cur.type == type) return;
    final list = [...state.exercises]..[cur.order] = cur.withType(type);
    state = state.copyWith(exercises: list);
  }

  /// Adds one more planned set to the current exercise.
  void addSet() {
    final cur = state.current;
    if (cur == null) return;
    final list = [...state.exercises]
      ..[cur.order] = cur.copyWith(plannedSets: cur.plannedSets + 1);
    state = state.copyWith(exercises: list);
  }

  void skipExercise() {
    state = state.copyWith(
      currentOrder: nextUnfinishedAfter(state) ?? state.currentOrder,
    );
  }

  Future<void> addExercise(String exerciseId) async {
    final ex = await _exercise(exerciseId);
    state = state.copyWith(
      exercises: [
        ...state.exercises,
        SessionExercise(
          exercise: ex,
          order: state.exercises.length,
          plannedSets: _defaultPlannedSets,
          restSeconds: _defaultRestSeconds,
        ),
      ],
    );
  }

  void goToExercise(int order) {
    if (order < 0 || order >= state.exercises.length) return;
    state = state.copyWith(currentOrder: order);
  }

  Future<void> finish() async {
    final id = state.workoutId;
    if (id == null) return;
    if (!state.hasWorkingSets) {
      // An empty or warm-up-only workout does not count as trained and would
      // only silence reminders; drop it instead of keeping the row.
      await discard();
      return;
    }
    await ref.read(workoutRepoProvider).finish(id);
    await _clearExpansion(id);
    try {
      await ref.read(estimateServiceProvider).recordFinish(id);
    } catch (_) {
      // Learning from this workout is optional; finishing must not fail.
    }
    try {
      await ref.read(webhookServiceProvider).enqueue(id);
    } catch (_) {
      // The webhook is optional; finishing must not fail.
    }
    requestReminderRebuild(ref);
    requestAutoBackup(ref);
    state = const WorkoutSessionState();
  }

  /// Deletes the in-progress workout and its sets.
  Future<void> discard() async {
    final id = state.workoutId;
    if (id == null) return;
    await ref.read(workoutRepoProvider).discard(id);
    await _clearExpansion(id);
    try {
      await ref.read(estimateServiceProvider).discardSnapshot(id);
    } catch (_) {
      // A leftover snapshot is harmless.
    }
    requestReminderRebuild(ref);
    state = const WorkoutSessionState();
  }

  /// Stores the routine's base estimate as it is now, to learn from once the
  /// workout finishes.
  Future<void> _snapshotEstimate(
    int workoutId,
    List<ExpandedItem> expanded,
  ) async {
    try {
      final setSeconds = await ref.read(settingsRepoProvider).setSeconds();
      final base = expandedBaseSeconds(expanded, setSeconds);
      if (base == null) return;
      await ref.read(estimateServiceProvider).storeSnapshot(workoutId, base);
    } catch (_) {
      // Without a snapshot the workout just teaches nothing.
    }
  }

  Future<void> _clearExpansion(int workoutId) async {
    try {
      await ref.read(settingsRepoProvider).clearExpansion(workoutId);
    } catch (_) {
      // A leftover snapshot is harmless.
    }
  }

  Future<DateTime> _startedAt(int workoutId) async {
    final db = ref.read(databaseProvider);
    final w = await (db.select(
      db.workouts,
    )..where((w) => w.id.equals(workoutId))).getSingle();
    return w.startedAt;
  }

  Future<Exercise> _exercise(String id) {
    final db = ref.read(databaseProvider);
    return (db.select(db.exercises)..where((e) => e.id.equals(id))).getSingle();
  }

  Future<SessionExercise> _fromExpanded(
    ExpandedItem item,
    int routineId,
    int order,
  ) async => SessionExercise(
    exercise: await _exercise(item.exerciseId),
    order: order,
    plannedSets: item.targetSets,
    restSeconds: item.restSeconds,
    target: item.toTarget(routineId, order),
    typeOverride: item.setType,
    group: item.group,
  );

  SessionExercise _fromItem(RoutineExercise item, Exercise ex, int order) =>
      SessionExercise(
        exercise: ex,
        order: order,
        plannedSets: item.targetSets,
        restSeconds: item.restSeconds,
        target: item,
        typeOverride: item.setType,
      );
}
