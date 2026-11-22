import '../data/db.dart';

class SetValues {
  const SetValues({this.weightKg, this.reps, this.seconds});

  final double? weightKg;
  final int? reps;
  final int? seconds;
}

/// Suggested values for the next set: the working set at the same index last
/// time, else the last working set last time, else the routine target.
SetValues prefillFor({
  required int setIndex,
  required List<WorkoutSet> lastSession,
  required RoutineExercise? target,
}) {
  final working = lastSession.where((s) => !s.isWarmup).toList();
  if (working.isNotEmpty) {
    final s = setIndex < working.length ? working[setIndex] : working.last;
    return SetValues(weightKg: s.weightKg, reps: s.reps, seconds: s.seconds);
  }
  if (target != null) {
    return SetValues(
      weightKg: target.targetWeightKg,
      reps: target.targetReps,
      seconds: target.targetSeconds,
    );
  }
  return const SetValues();
}
