import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/muscle_volume.dart';
import 'package:record_to_fit/domain/muscles.dart';
import 'package:record_to_fit/domain/week_compare.dart';

MuscleSet _set(DateTime at, {bool warmup = false}) => MuscleSet(
  exerciseName: 'x',
  primary: const [Muscle.chest],
  secondary: const [],
  completedAt: at,
  weightKg: 50,
  reps: 10,
  isWarmup: warmup,
);

Workout _w(int id, DateTime start, {bool finished = true}) => Workout(
  id: id,
  startedAt: start,
  finishedAt: finished ? start.add(const Duration(hours: 1)) : null,
);

void main() {
  // Thursday; this week started Monday 21 December.
  final now = DateTime(2026, 12, 24, 12);

  test('splits this week so far from last week; ignores older and warm-ups', () {
    final (thisWeek, lastWeek) = compareWeeks(
      now: now,
      workouts: [
        _w(1, DateTime(2026, 12, 21, 18)),
        _w(2, DateTime(2026, 12, 23, 18)),
        _w(3, DateTime(2026, 12, 24, 9), finished: false),
        _w(4, DateTime(2026, 12, 14, 18)),
        _w(5, DateTime(2026, 12, 20, 23)),
        _w(6, DateTime(2026, 12, 13, 18)),
      ],
      sets: [
        _set(DateTime(2026, 12, 21, 18)),
        _set(DateTime(2026, 12, 21, 18), warmup: true),
        _set(DateTime(2026, 12, 23, 18)),
        _set(DateTime(2026, 12, 20, 23, 30)),
        _set(DateTime(2026, 12, 13, 18)),
      ],
    );
    expect(thisWeek.workouts, 2);
    expect(thisWeek.sets, 2);
    expect(thisWeek.volumeKg, 1000);
    expect(lastWeek.workouts, 2);
    expect(lastWeek.sets, 1);
    expect(lastWeek.volumeKg, 500);
  });

  test('nothing logged gives zeros', () {
    final (a, b) = compareWeeks(now: now, workouts: const [], sets: const []);
    expect([a.workouts, a.sets, a.volumeKg], [0, 0, 0]);
    expect([b.workouts, b.sets, b.volumeKg], [0, 0, 0]);
  });
}
