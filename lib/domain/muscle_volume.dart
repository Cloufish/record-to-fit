import '../data/db.dart';
import 'bodyweight_load.dart';
import 'muscles.dart';
import 'plan.dart';
import 'set_type.dart';

/// Share of a set credited to a secondary muscle.
const double secondaryCredit = 0.5;

/// One logged set with the muscles its exercise works.
class MuscleSet {
  const MuscleSet({
    required this.exerciseName,
    required this.primary,
    required this.secondary,
    required this.completedAt,
    this.weightKg,
    this.reps,
    this.seconds,
    this.isWarmup = false,
    this.setType = SetType.weightReps,
    this.category,
    this.precomputedKg,
  });

  /// Builds a set with its volume resolved: [share] of [bodyWeightKg] counts
  /// for bodyweight, assisted and timed-hold sets.
  factory MuscleSet.from(
    WorkoutSet s,
    Exercise e, {
    double? share,
    double? bodyWeightKg,
  }) => MuscleSet(
    exerciseName: e.name,
    primary: [for (final n in e.primaryMuscles) ?Muscle.fromDb(n)],
    secondary: [for (final n in e.secondaryMuscles) ?Muscle.fromDb(n)],
    completedAt: s.completedAt,
    weightKg: s.weightKg,
    reps: s.reps,
    seconds: s.seconds,
    isWarmup: s.isWarmup,
    setType: s.setType,
    category: e.category,
    precomputedKg: effectiveLoadKg(
      type: s.setType,
      category: e.category,
      weightKg: s.weightKg,
      reps: s.reps,
      seconds: s.seconds,
      share: share ?? defaultShareFor(e.name),
      bodyWeightKg: bodyWeightKg,
    ),
  );

  final String exerciseName;
  final List<Muscle> primary;
  final List<Muscle> secondary;
  final DateTime completedAt;
  final double? weightKg;
  final int? reps;
  final int? seconds;
  final bool isWarmup;
  final SetType setType;
  final String? category;
  final double? precomputedKg;

  /// Volume of this set in kg, body weight included. Built by [from]; sets
  /// made directly count weight x reps.
  double get loadKg => precomputedKg ?? (weightKg ?? 0) * (reps ?? 0);

  double get volumeKg => loadKg;

  /// Whether the set's volume depends on the body weight.
  bool get usesBodyWeight => switch (setType) {
    SetType.weightReps => false,
    SetType.bodyweightReps || SetType.assisted => true,
    SetType.timed => category != 'cardio' && category != 'stretching',
  };
}

/// Credited volume: kilograms (weight x reps) and sets.
class Credit {
  const Credit(this.kg, this.sets);
  static const zero = Credit(0, 0);
  final double kg;
  final double sets;
  Credit operator +(Credit o) => Credit(kg + o.kg, sets + o.sets);
}

/// A muscle's credited volume and where it came from.
class MuscleTotals {
  const MuscleTotals(this.total, this.byExercise);
  final Credit total;
  final Map<String, Credit> byExercise;
  double get kg => total.kg;
  double get sets => total.sets;
}

/// Per-muscle volume: primary muscles get full credit, secondary half.
/// Warm-up sets are ignored. A muscle listed twice on one exercise is
/// credited once, at its highest share.
Map<Muscle, MuscleTotals> muscleTotals(Iterable<MuscleSet> sets) {
  final totals = <Muscle, Credit>{};
  final parts = <Muscle, Map<String, Credit>>{};
  for (final s in sets) {
    if (s.isWarmup) continue;
    final share = <Muscle, double>{
      for (final m in s.secondary) m: secondaryCredit,
      for (final m in s.primary) m: 1,
    };
    share.forEach((m, f) {
      final c = Credit(s.volumeKg * f, f);
      totals[m] = (totals[m] ?? Credit.zero) + c;
      final by = parts.putIfAbsent(m, () => {});
      by[s.exerciseName] = (by[s.exerciseName] ?? Credit.zero) + c;
    });
  }
  return {for (final m in totals.keys) m: MuscleTotals(totals[m]!, parts[m]!)};
}

/// Per-muscle intensity 0..1 against the highest value; all 0 when [values]
/// has no positive entry.
Map<Muscle, double> normalizedIntensity(Map<Muscle, double> values) {
  var max = 0.0;
  for (final v in values.values) {
    if (v > max) max = v;
  }
  if (max <= 0) return const {};
  return {for (final e in values.entries) e.key: (e.value / max).clamp(0, 1)};
}

/// Monday 00:00 (local) of the week containing [d].
DateTime mondayOf(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// One calendar week (Monday start) of training.
class WeekBucket {
  const WeekBucket({
    required this.weekStart,
    this.volumeKg = 0,
    this.durationSeconds = 0,
    this.workouts = 0,
  });
  final DateTime weekStart;
  final double volumeKg;
  final int durationSeconds;
  final int workouts;
}

/// Weekly volume (non-warm-up kg), time and workout count from the week of
/// [from] through the week of [to], zero-filled. Only finished workouts count
/// toward time and workouts, placed by their start.
List<WeekBucket> weeklyBuckets({
  required Iterable<MuscleSet> sets,
  required Iterable<Workout> workouts,
  required DateTime from,
  required DateTime to,
}) {
  final first = mondayOf(from);
  final last = mondayOf(to);
  final keys = <DateTime>[];
  for (var w = first; !w.isAfter(last); w = addDays(w, 7)) {
    keys.add(w);
  }
  final kg = {for (final k in keys) k: 0.0};
  final secs = {for (final k in keys) k: 0};
  final count = {for (final k in keys) k: 0};
  for (final s in sets) {
    if (s.isWarmup) continue;
    final k = mondayOf(s.completedAt);
    if (kg.containsKey(k)) kg[k] = kg[k]! + s.volumeKg;
  }
  for (final w in workouts) {
    final end = w.finishedAt;
    if (end == null) continue;
    final k = mondayOf(w.startedAt);
    if (!count.containsKey(k)) continue;
    count[k] = count[k]! + 1;
    secs[k] = secs[k]! + end.difference(w.startedAt).inSeconds;
  }
  return [
    for (final k in keys)
      WeekBucket(
        weekStart: k,
        volumeKg: kg[k]!,
        durationSeconds: secs[k]!,
        workouts: count[k]!,
      ),
  ];
}
