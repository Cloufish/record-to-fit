import '../data/db.dart' show Workout;
import 'muscle_volume.dart';
import 'plan.dart';

/// One week's totals: finished workouts, working sets and volume.
class WeekTotals {
  const WeekTotals({
    required this.workouts,
    required this.sets,
    required this.volumeKg,
  });

  static const zero = WeekTotals(workouts: 0, sets: 0, volumeKg: 0);

  final int workouts;
  final int sets;
  final double volumeKg;
}

/// This week so far and all of last week (Monday starts), from [sets] and
/// [workouts] covering both. Warm-ups are left out; a workout counts in the
/// week it started.
(WeekTotals thisWeek, WeekTotals lastWeek) compareWeeks({
  required Iterable<MuscleSet> sets,
  required Iterable<Workout> workouts,
  required DateTime now,
}) {
  final thisMonday = mondayOf(now);
  final lastMonday = addDays(thisMonday, -7);
  final nextMonday = addDays(thisMonday, 7);
  int week(DateTime t) => t.isBefore(lastMonday) || !t.isBefore(nextMonday)
      ? -1
      : t.isBefore(thisMonday)
      ? 1
      : 0;
  final count = [0, 0];
  final setCount = [0, 0];
  final kg = [0.0, 0.0];
  for (final w in workouts) {
    if (w.finishedAt == null) continue;
    final i = week(w.startedAt);
    if (i >= 0) count[i]++;
  }
  for (final s in sets) {
    if (s.isWarmup) continue;
    final i = week(s.completedAt);
    if (i < 0) continue;
    setCount[i]++;
    kg[i] += s.volumeKg;
  }
  WeekTotals at(int i) =>
      WeekTotals(workouts: count[i], sets: setCount[i], volumeKg: kg[i]);
  return (at(0), at(1));
}
