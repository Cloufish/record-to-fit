import '../data/db.dart' show WorkoutSet;
import 'best_set.dart';
import 'duration_format.dart';
import 'set_type.dart';
import 'units.dart';

/// One all-time record for an exercise, with the workout it came from.
class ExerciseRecord {
  const ExerciseRecord({
    required this.title,
    required this.value,
    required this.date,
    required this.workoutId,
    this.detail,
  });

  final String title;

  /// Headline text, already in the display unit.
  final String value;

  /// Secondary text (the set a derived value came from), if any.
  final String? detail;
  final DateTime date;
  final int workoutId;
}

/// All-time records over working sets of finished workouts, in display order.
/// Warm-ups are ignored and only sets logged as [type] count; on ties the
/// earliest session keeps the record. Best set volume uses [load].
List<ExerciseRecord> exerciseRecords(
  SetType type,
  List<SessionSets> allSessions, {
  WeightUnit unit = WeightUnit.kg,
  SetLoad load = loggedLoadKg,
}) {
  final sessions = sessionsOfType(type, allSessions);
  // Earliest session first so a strict improvement is needed to take over.
  final ordered = [...sessions]..sort((a, b) => a.$1.compareTo(b.$1));
  final sets = <(DateTime, WorkoutSet)>[
    for (final (date, all) in ordered)
      for (final s in all)
        if (!s.isWarmup) (date, s),
  ];

  ExerciseRecord? record(
    String title,
    double? Function(WorkoutSet s) score,
    String Function(WorkoutSet s) value, {
    String Function(WorkoutSet s)? detail,
  }) {
    (DateTime, WorkoutSet)? top;
    double? topScore;
    for (final e in sets) {
      final sc = score(e.$2);
      if (sc == null) continue;
      if (topScore == null || sc > topScore) {
        top = e;
        topScore = sc;
      }
    }
    if (top == null) return null;
    return ExerciseRecord(
      title: title,
      value: value(top.$2),
      detail: detail?.call(top.$2),
      date: top.$1,
      workoutId: top.$2.workoutId,
    );
  }

  String w(double kg) => formatWeight(kg, unit);
  String kgReps(WorkoutSet s) => '${w(s.weightKg!)} × ${s.reps}';

  final records = switch (type) {
    SetType.weightReps => [
      record(
        'Heaviest weight',
        (s) => s.weightKg,
        (s) => '${w(s.weightKg!)} × ${s.reps ?? 0}',
      ),
      record(
        'Best est. 1RM',
        (s) => s.weightKg == null || s.reps == null
            ? null
            : estimatedOneRepMax(s.weightKg!, s.reps!),
        (s) => w(estimatedOneRepMax(s.weightKg!, s.reps!)),
        detail: (s) => 'from ${kgReps(s)}',
      ),
      record(
        'Best set volume',
        (s) => s.weightKg == null || s.reps == null ? null : load(s),
        (s) => '${kgReps(s)} = ${w(load(s))}',
      ),
      record(
        'Most reps in one set',
        (s) => s.reps?.toDouble(),
        (s) => '${s.reps} reps',
        detail: (s) => s.weightKg == null ? '' : 'at ${w(s.weightKg!)}',
      ),
    ],
    SetType.bodyweightReps => [
      record(
        'Most reps',
        (s) => s.reps?.toDouble(),
        (s) => '${s.reps} reps',
        detail: (s) => (s.weightKg ?? 0) > 0 ? '+${w(s.weightKg!)}' : '',
      ),
      record(
        'Best added-weight set',
        (s) => (s.weightKg ?? 0) <= 0 || s.reps == null
            ? null
            : s.weightKg! * s.reps!,
        (s) => '+${w(s.weightKg!)} × ${s.reps}',
      ),
    ],
    SetType.timed => [
      record(
        'Longest time',
        (s) => s.seconds?.toDouble(),
        (s) => formatDuration(s.seconds!),
      ),
    ],
    SetType.assisted => [
      record(
        'Lowest assistance',
        (s) => s.weightKg == null ? null : -s.weightKg!,
        (s) => '${w(s.weightKg!)} × ${s.reps ?? 0}',
      ),
    ],
  };

  return [
    for (final r in records)
      if (r != null)
        ExerciseRecord(
          title: r.title,
          value: r.value,
          detail: (r.detail ?? '').isEmpty ? null : r.detail,
          date: r.date,
          workoutId: r.workoutId,
        ),
  ];
}
