import '../domain/bodyweight_load.dart';
import '../domain/units.dart';
import '../domain/workout_summary.dart';
import 'workout_repo.dart';

/// Loads the summary of finished workout [workoutId], or null when it does
/// not exist or is not finished. [shares] and [bodyWeights] feed the volume
/// the same way the rest of the app counts it (body weight included).
Future<WorkoutSummary?> loadWorkoutSummary(
  WorkoutRepo repo,
  int workoutId, {
  Map<String, double> shares = const {},
  List<(DateTime, double)> bodyWeights = const [],
  WeightUnit unit = WeightUnit.kg,
}) async {
  final w = await repo.byId(workoutId);
  if (w == null || w.finishedAt == null) return null;
  final sets = await repo.setsWithExercisesFor(workoutId);

  double? previousVolume;
  if (w.routineId != null) {
    final prev = await repo.previousOfRoutine(
      w.routineId!,
      before: w.startedAt,
      excludeWorkoutId: w.id,
    );
    if (prev != null) {
      previousVolume = workoutVolumeKg(
        await repo.setsWithExercisesFor(prev.id),
        shares: shares,
        history: bodyWeights,
      );
    }
  }

  final ids = {for (final (_, e) in sets) e.id};
  final history = {
    for (final id in ids) id: await repo.sessionsForExercise(id),
  };

  return buildWorkoutSummary(
    workoutId: w.id,
    routineName: w.routineName,
    startedAt: w.startedAt,
    finishedAt: w.finishedAt!,
    sets: sets,
    volumeKg: workoutVolumeKg(sets, shares: shares, history: bodyWeights),
    previousVolumeKg: previousVolume,
    history: history,
    note: w.note,
    unit: unit,
  );
}

/// A record set by a finished workout, with when it was set.
typedef DatedRecord = (DateTime date, SummaryRecord record);

/// All-time records still standing that workouts started in [from, to) set,
/// newest first, at most [limit].
Future<List<DatedRecord>> loadRecentRecords(
  WorkoutRepo repo,
  DateTime from,
  DateTime to, {
  WeightUnit unit = WeightUnit.kg,
  int limit = 8,
}) async {
  final workouts = await repo.finishedWorkoutsBetween(from, to);
  workouts.sort((a, b) => b.startedAt.compareTo(a.startedAt));
  final out = <DatedRecord>[];
  for (final w in workouts) {
    final s = await loadWorkoutSummary(repo, w.id, unit: unit);
    for (final r in s?.records ?? const <SummaryRecord>[]) {
      out.add((w.startedAt, r));
      if (out.length >= limit) return out;
    }
  }
  return out;
}
