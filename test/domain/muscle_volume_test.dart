import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/muscle_volume.dart';
import 'package:record_to_fit/domain/muscles.dart';

MuscleSet _set(
  String ex,
  List<Muscle> primary,
  List<Muscle> secondary, {
  double? kg = 100,
  int? reps = 10,
  bool warmup = false,
  DateTime? at,
}) => MuscleSet(
  exerciseName: ex,
  primary: primary,
  secondary: secondary,
  weightKg: kg,
  reps: reps,
  isWarmup: warmup,
  completedAt: at ?? DateTime(2026, 11, 25, 10),
);

Workout _w(DateTime start, DateTime? end) =>
    Workout(id: 1, startedAt: start, finishedAt: end);

void main() {
  group('muscleTotals', () {
    test('primary credited fully, secondary half, warm-ups excluded', () {
      final t = muscleTotals([
        _set('Bench', [Muscle.chest], [Muscle.triceps, Muscle.shoulders]),
        _set('Bench', [Muscle.chest], [Muscle.triceps], kg: 50, reps: 10),
        _set('Bench', [Muscle.chest], [Muscle.triceps], warmup: true),
      ]);
      expect(t[Muscle.chest]!.kg, 1500);
      expect(t[Muscle.chest]!.sets, 2);
      expect(t[Muscle.triceps]!.kg, 750);
      expect(t[Muscle.triceps]!.sets, 1);
      expect(t[Muscle.shoulders]!.sets, 0.5);
      expect(t.containsKey(Muscle.lats), isFalse);
    });

    test('sets without weight count sets but no kg; byExercise splits', () {
      final t = muscleTotals([
        _set('Pull-up', [Muscle.lats], [Muscle.biceps], kg: null),
        _set('Row', [Muscle.lats], [], kg: 60, reps: 10),
      ]);
      expect(t[Muscle.lats]!.sets, 2);
      expect(t[Muscle.lats]!.kg, 600);
      expect(t[Muscle.lats]!.byExercise['Pull-up']!.kg, 0);
      expect(t[Muscle.lats]!.byExercise['Row']!.kg, 600);
      expect(t[Muscle.biceps]!.sets, 0.5);
    });

    test('a muscle both primary and secondary is credited once, fully', () {
      final t = muscleTotals([
        _set('X', [Muscle.chest], [Muscle.chest]),
      ]);
      expect(t[Muscle.chest]!.sets, 1);
    });
  });

  group('normalizedIntensity', () {
    test('divides by max and guards zero', () {
      final n = normalizedIntensity({Muscle.chest: 200, Muscle.lats: 50});
      expect(n[Muscle.chest], 1);
      expect(n[Muscle.lats], 0.25);
      expect(normalizedIntensity({Muscle.chest: 0}), isEmpty);
      expect(normalizedIntensity({}), isEmpty);
    });
  });

  group('weeklyBuckets', () {
    test('mondayOf is a local Monday midnight', () {
      expect(mondayOf(DateTime(2026, 11, 29, 23, 59)), DateTime(2026, 11, 23));
      expect(mondayOf(DateTime(2026, 11, 23)), DateTime(2026, 11, 23));
      expect(mondayOf(DateTime(2026, 11, 1)), DateTime(2026, 10, 26));
    });

    test('Monday-start weeks, zero filled, warm-ups out', () {
      final b = weeklyBuckets(
        sets: [
          _set('A', [Muscle.chest], [], at: DateTime(2026, 11, 22, 23, 30)),
          _set('A', [Muscle.chest], [], at: DateTime(2026, 11, 23, 0, 10)),
          _set(
            'A',
            [Muscle.chest],
            [],
            warmup: true,
            at: DateTime(2026, 11, 24),
          ),
        ],
        workouts: const [],
        from: DateTime(2026, 11, 9),
        to: DateTime(2026, 11, 29),
      );
      expect(
        [for (final w in b) w.weekStart],
        [DateTime(2026, 11, 9), DateTime(2026, 11, 16), DateTime(2026, 11, 23)],
      );
      expect([for (final w in b) w.volumeKg], [0, 1000, 1000]);
    });

    test('duration and count come from finished workouts only', () {
      final b = weeklyBuckets(
        sets: const [],
        workouts: [
          _w(DateTime(2026, 11, 23, 9), DateTime(2026, 11, 23, 10)),
          _w(DateTime(2026, 11, 25, 9), DateTime(2026, 11, 25, 9, 30)),
          _w(DateTime(2026, 11, 26, 9), null),
        ],
        from: DateTime(2026, 11, 23),
        to: DateTime(2026, 11, 29),
      );
      expect(b.single.workouts, 2);
      expect(b.single.durationSeconds, 5400);
    });
  });
}
