import '../data/db.dart' show Exercise, WorkoutSet;
import 'best_set.dart';
import 'exercise_records.dart';
import 'set_type.dart';
import 'units.dart';

/// One exercise of a finished workout: its working sets and the best of them.
class SummaryExercise {
  const SummaryExercise({
    required this.exercise,
    required this.workingSets,
    required this.best,
  });

  final Exercise exercise;
  final int workingSets;

  /// The strongest working set, or null when only warm-ups were logged.
  final WorkoutSet? best;
}

/// An all-time record that this workout set.
class SummaryRecord {
  const SummaryRecord({
    required this.exerciseName,
    required this.title,
    required this.value,
  });

  final String exerciseName;
  final String title;
  final String value;
}

/// What a finished workout amounted to, for the screen shown after Finish.
class WorkoutSummary {
  const WorkoutSummary({
    required this.title,
    required this.startedAt,
    required this.duration,
    required this.workingSets,
    required this.volumeKg,
    required this.previousVolumeKg,
    required this.exercises,
    required this.records,
    required this.note,
  });

  /// The routine's name, or "Workout" for a free workout.
  final String title;
  final DateTime startedAt;
  final Duration duration;
  final int workingSets;
  final double volumeKg;

  /// Volume of the last earlier finished workout of the same routine.
  final double? previousVolumeKg;
  final List<SummaryExercise> exercises;
  final List<SummaryRecord> records;
  final String? note;

  double? get volumeChangeKg =>
      previousVolumeKg == null ? null : volumeKg - previousVolumeKg!;
}

/// The best working set of one exercise: highest e1RM for weight x reps,
/// most reps (then added weight) for bodyweight, longest hold for timed,
/// least assistance (then most reps) for assisted.
WorkoutSet? bestWorkingSet(Iterable<WorkoutSet> sets) {
  WorkoutSet? top;
  num score(WorkoutSet s) => switch (s.setType) {
    SetType.weightReps =>
      s.weightKg == null || s.reps == null
          ? 0
          : estimatedOneRepMax(s.weightKg!, s.reps!),
    SetType.bodyweightReps => (s.reps ?? 0) * 1000 + (s.weightKg ?? 0),
    SetType.timed => s.seconds ?? 0,
    SetType.assisted => -(s.weightKg ?? 0) * 1000 + (s.reps ?? 0),
  };
  for (final s in sets) {
    if (s.isWarmup) continue;
    if (top == null || score(s) > score(top)) top = s;
  }
  return top;
}

/// Builds the summary of workout [workoutId] from its [sets] (in workout
/// order) and, per exercise id, every finished session of that exercise
/// including this one ([history]). A record counts only when the exercise
/// had an earlier session of the same set type: a first attempt beats
/// nothing.
WorkoutSummary buildWorkoutSummary({
  required int workoutId,
  required String? routineName,
  required DateTime startedAt,
  required DateTime finishedAt,
  required List<(WorkoutSet, Exercise)> sets,
  required double volumeKg,
  required double? previousVolumeKg,
  required Map<String, List<SessionSets>> history,
  String? note,
  WeightUnit unit = WeightUnit.kg,
}) {
  final byExercise = <String, List<WorkoutSet>>{};
  final exercises = <String, Exercise>{};
  for (final (s, e) in sets) {
    byExercise.putIfAbsent(e.id, () => []).add(s);
    exercises[e.id] = e;
  }

  final records = <SummaryRecord>[];
  for (final MapEntry(key: id, value: own) in byExercise.entries) {
    final sessions = history[id] ?? const <SessionSets>[];
    final types = {
      for (final s in own)
        if (!s.isWarmup) s.setType,
    };
    for (final type in SetType.values.where(types.contains)) {
      final earlier = sessionsOfType(type, [
        for (final (date, all) in sessions)
          if (date.isBefore(startedAt))
            (
              date,
              [
                for (final s in all)
                  if (s.workoutId != workoutId && !s.isWarmup) s,
              ],
            ),
      ]);
      if (earlier.isEmpty) continue;
      for (final r in exerciseRecords(type, sessions, unit: unit)) {
        if (r.workoutId != workoutId) continue;
        records.add(
          SummaryRecord(
            exerciseName: exercises[id]!.name,
            title: r.title,
            value: r.value,
          ),
        );
      }
    }
  }

  final trimmed = note?.trim();
  return WorkoutSummary(
    title: routineName ?? 'Workout',
    startedAt: startedAt,
    duration: finishedAt.difference(startedAt),
    workingSets: sets.where((e) => !e.$1.isWarmup).length,
    volumeKg: volumeKg,
    previousVolumeKg: previousVolumeKg,
    exercises: [
      for (final MapEntry(key: id, value: own) in byExercise.entries)
        SummaryExercise(
          exercise: exercises[id]!,
          workingSets: own.where((s) => !s.isWarmup).length,
          best: bestWorkingSet(own),
        ),
    ],
    records: records,
    note: (trimmed?.isEmpty ?? true) ? null : trimmed,
  );
}
