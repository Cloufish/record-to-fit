import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/prefill.dart';
import 'package:record_to_fit/domain/set_type.dart';

WorkoutSet s(int i, double w, int reps, {bool warmup = false}) => WorkoutSet(
  id: i,
  workoutId: 1,
  exerciseId: 'a',
  exerciseOrder: 0,
  setIndex: i,
  setType: SetType.weightReps,
  weightKg: w,
  reps: reps,
  seconds: null,
  isWarmup: warmup,
  completedAt: DateTime(2026, 1, 1),
);

RoutineExercise t({int? reps, double? weightKg, int? seconds}) =>
    RoutineExercise(
      id: 1,
      routineId: 1,
      exerciseId: 'a',
      position: 0,
      targetSets: 3,
      targetReps: reps,
      targetWeightKg: weightKg,
      targetSeconds: seconds,
      restSeconds: 90,
    );

void main() {
  test('prefill uses same set index from last time', () {
    final last = [s(0, 80, 8), s(1, 80, 8), s(2, 80, 7)];
    expect(prefillFor(setIndex: 2, lastSession: last, target: null).reps, 7);
  });
  test('prefill skips warm-ups and falls back to last working set', () {
    final last = [s(0, 40, 10, warmup: true), s(1, 80, 8)];
    expect(prefillFor(setIndex: 0, lastSession: last, target: null).weightKg, 80);
    expect(prefillFor(setIndex: 5, lastSession: last, target: null).weightKg, 80);
  });
  test('prefill falls back to routine target', () {
    final v = prefillFor(
      setIndex: 0,
      lastSession: [],
      target: t(reps: 10, weightKg: 60),
    );
    expect(v.weightKg, 60);
    expect(v.reps, 10);
  });
  test('prefill is empty with no history and no target', () {
    final v = prefillFor(setIndex: 0, lastSession: [], target: null);
    expect(v.weightKg, isNull);
    expect(v.reps, isNull);
    expect(v.seconds, isNull);
  });
  test('prefill ignores warm-up-only history and uses target', () {
    final v = prefillFor(
      setIndex: 0,
      lastSession: [s(0, 40, 10, warmup: true)],
      target: t(seconds: 30),
    );
    expect(v.seconds, 30);
    expect(v.weightKg, isNull);
  });
}
