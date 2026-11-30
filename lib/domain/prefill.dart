import '../data/db.dart';
import 'duration_format.dart';
import 'set_type.dart';
import 'units.dart';

class SetValues {
  const SetValues({this.weightKg, this.reps, this.seconds, this.rpe});

  final double? weightKg;
  final int? reps;
  final int? seconds;

  /// Rate of perceived exertion, never prefilled.
  final double? rpe;
}

/// "8" or "8.5".
String formatRpe(double v) =>
    v == v.truncateToDouble() ? v.toInt().toString() : v.toString();

/// Suggested values for the next set: the working set at the same index last
/// time, else the last working set last time, else the routine target.
///
/// With [type], only last-time sets of the same kind (timed or rep-based)
/// count, so logging a plank as reps does not suggest last time's seconds.
SetValues prefillFor({
  required int setIndex,
  required List<WorkoutSet> lastSession,
  required RoutineExercise? target,
  SetType? type,
}) {
  final working = lastSession
      .where(
        (s) =>
            !s.isWarmup &&
            (type == null ||
                (s.setType == SetType.timed) == (type == SetType.timed)),
      )
      .toList();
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

/// Progression hint preferences: the master switch and the weight step in kg
/// (lb users see and enter it in lb).
class ProgressionSettings {
  const ProgressionSettings({
    required this.enabled,
    required this.weightStepKg,
  });

  final bool enabled;
  final double weightStepKg;

  static const defaults = ProgressionSettings(enabled: true, weightStepKg: 2.5);

  /// The step a lb user gets until they choose one: 5 lb, stored as kg.
  static final defaultLbStepKg = toKg(5, WeightUnit.lb);

  /// Largest step the settings accept.
  static const maxStepKg = 20.0;

  /// Null when [kg] is a usable step, else the reason it is not.
  static String? validateStepKg(double kg) {
    if (!(kg > 0)) return 'The step must be above 0';
    if (kg > maxStepKg) return 'The step can be at most 20 kg';
    return null;
  }

  ProgressionSettings copyWith({bool? enabled, double? weightStepKg}) =>
      ProgressionSettings(
        enabled: enabled ?? this.enabled,
        weightStepKg: weightStepKg ?? this.weightStepKg,
      );

  @override
  bool operator ==(Object other) =>
      other is ProgressionSettings &&
      other.enabled == enabled &&
      other.weightStepKg == weightStepKg;

  @override
  int get hashCode => Object.hash(enabled, weightStepKg);
}

class ProgressionHint {
  const ProgressionHint(this.text);

  final String text;
}

/// [prefillFor], stepped up when the last session met the routine target.
///
/// A hint applies only when [target] has a rep (or seconds) goal, the last
/// session had at least `targetSets` working sets and every one reached the
/// goal. Otherwise this is exactly [prefillFor] with no hint.
({SetValues values, ProgressionHint? hint}) prefillWithProgression({
  required int setIndex,
  required List<WorkoutSet> lastSession,
  required RoutineExercise? target,
  required SetType type,
  required ProgressionSettings settings,
  required WeightUnit unit,
  String? category,
}) {
  final base = prefillFor(
    setIndex: setIndex,
    lastSession: lastSession,
    target: target,
    type: type,
  );
  ({SetValues values, ProgressionHint? hint}) plain() =>
      (values: base, hint: null);
  // Cardio sessions have no meaningful "+5 s" step.
  if (!settings.enabled || target == null || category == 'cardio') {
    return plain();
  }

  final timed = type == SetType.timed;
  final goal = timed ? target.targetSeconds : target.targetReps;
  if (goal == null) return plain();
  final working = lastSession
      .where((s) => !s.isWarmup && (s.setType == SetType.timed) == timed)
      .toList();
  if (working.isEmpty || working.length < target.targetSets) return plain();
  for (final s in working) {
    final done = timed ? s.seconds : s.reps;
    if (done == null || done < goal) return plain();
  }

  final hit = timed
      ? '${target.targetSets} × ${formatDuration(goal)}'
      : '${target.targetSets} × $goal';
  final step = settings.weightStepKg;
  switch (type) {
    case SetType.weightReps:
      final w = base.weightKg;
      if (w == null) return plain();
      return (
        values: SetValues(weightKg: w + step, reps: base.reps),
        hint: ProgressionHint(
          '↑ +${formatWeight(step, unit)} — you hit $hit last time',
        ),
      );
    case SetType.bodyweightReps:
      final reps = base.reps;
      if (reps == null) return plain();
      return (
        values: SetValues(weightKg: base.weightKg, reps: reps + 1),
        hint: ProgressionHint('↑ +1 rep — you hit $hit last time'),
      );
    case SetType.timed:
      final seconds = base.seconds;
      if (seconds == null) return plain();
      return (
        values: SetValues(seconds: seconds + 5),
        hint: ProgressionHint('↑ +5 s — you hit $hit last time'),
      );
    case SetType.assisted:
      final w = base.weightKg;
      if (w == null || w <= 0) return plain();
      final next = w - step < 0 ? 0.0 : w - step;
      return (
        values: SetValues(weightKg: next, reps: base.reps),
        hint: ProgressionHint(
          '↓ −${formatWeight(w - next, unit)} assistance — you hit $hit last time',
        ),
      );
  }
}
