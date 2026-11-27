import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/best_set.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/units.dart';

WorkoutSet w(double kg, int reps, {bool warmup = false}) => WorkoutSet(
  id: 0,
  workoutId: 1,
  exerciseId: 'x',
  exerciseOrder: 0,
  setIndex: 0,
  setType: SetType.weightReps,
  weightKg: kg,
  reps: reps,
  seconds: null,
  isWarmup: warmup,
  completedAt: DateTime(2026),
);

WorkoutSet sec(int s) => WorkoutSet(
  id: 0,
  workoutId: 1,
  exerciseId: 'x',
  exerciseOrder: 0,
  setIndex: 0,
  setType: SetType.timed,
  weightKg: null,
  reps: null,
  seconds: s,
  isWarmup: false,
  completedAt: DateTime(2026),
);

SessionBest sb(double v) =>
    SessionBest(date: DateTime(2026), value: v, label: '$v');

void main() {
  final d1 = DateTime(2026, 11, 1), d2 = DateTime(2026, 11, 8);

  test('e1rm Epley', () {
    expect(estimatedOneRepMax(100, 1), 100);
    expect(estimatedOneRepMax(100, 10), closeTo(133.33, 0.01));
  });

  test('best per session by type, warm-ups ignored', () {
    final r = bestPerSession(SetType.weightReps, [
      (d2, [w(80, 8), w(120, 1, warmup: true)]),
      (d1, [w(75, 8)]),
    ]);
    expect(r.map((b) => b.value), [75, 80]);
    expect(r.last.label, '80 kg × 8');
    expect(
      bestPerSession(SetType.assisted, [
        (d1, [w(30, 8), w(20, 6)]),
      ]).single.value,
      20,
    );
    expect(
      bestPerSession(SetType.timed, [
        (d1, [sec(45), sec(60)]),
      ]).single.value,
      60,
    );
    expect(
      bestPerSession(SetType.timed, [
        (d1, [sec(45), sec(60)]),
      ]).single.label,
      '1:00',
    );
  });

  test('bodyweight most reps; empty sessions skipped; lb conversion', () {
    final r = bestPerSession(SetType.bodyweightReps, [
      (d1, [w(0, 10), w(5, 12)]),
      (d2, [w(50, 5, warmup: true)]),
    ]);
    expect(r.single.value, 12);
    expect(r.single.label, '12 reps (+5 kg)');
    final lb = bestPerSession(SetType.weightReps, [
      (d1, [w(45.359237, 5)]),
    ], unit: WeightUnit.lb);
    expect(lb.single.value, closeTo(100, 0.001));
  });

  test('e1rmPerSession', () {
    final r = e1rmPerSession([
      (d1, [w(100, 10), w(110, 1)]),
    ]);
    expect(r.single.value, closeTo(133.33, 0.01));
  });

  test('latestIfPersonalBest', () {
    expect(latestIfPersonalBest([]), isNull);
    expect(latestIfPersonalBest([sb(50)]), isNull);
    expect(latestIfPersonalBest([sb(50), sb(60), sb(70)])?.value, 70);
    expect(latestIfPersonalBest([sb(50), sb(70), sb(70)]), isNull);
    expect(
      latestIfPersonalBest([sb(30), sb(20)], lowerIsBetter: true)?.value,
      20,
    );
    expect(latestIfPersonalBest([sb(20), sb(30)], lowerIsBetter: true), isNull);
  });
}
