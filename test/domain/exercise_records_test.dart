import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/exercise_records.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/units.dart';

WorkoutSet _s(
  int workoutId,
  DateTime at, {
  double? kg,
  int? reps,
  int? seconds,
  bool warmup = false,
  SetType type = SetType.weightReps,
}) => WorkoutSet(
  id: workoutId * 100 + (reps ?? 0),
  workoutId: workoutId,
  exerciseId: 'x',
  exerciseOrder: 0,
  setIndex: 0,
  setType: type,
  weightKg: kg,
  reps: reps,
  seconds: seconds,
  isWarmup: warmup,
  completedAt: at,
);

final d1 = DateTime(2026, 1, 1);
final d2 = DateTime(2026, 2, 1);
final d3 = DateTime(2026, 3, 1);

ExerciseRecord _rec(List<ExerciseRecord> r, String title) =>
    r.firstWhere((e) => e.title == title);

void main() {
  test('weightReps: all four records with their source workouts', () {
    final r = exerciseRecords(SetType.weightReps, [
      (d1, [_s(1, d1, kg: 100, reps: 3), _s(1, d1, kg: 60, reps: 12)]),
      (d2, [_s(2, d2, kg: 80, reps: 8)]),
    ]);
    expect(r.map((e) => e.title), [
      'Heaviest weight',
      'Best est. 1RM',
      'Best set volume',
      'Most reps in one set',
    ]);
    final heavy = _rec(r, 'Heaviest weight');
    expect((heavy.value, heavy.workoutId, heavy.date), ('100 kg × 3', 1, d1));
    final orm = _rec(r, 'Best est. 1RM');
    // 100 x 3 -> 110 beats 80 x 8 -> 101.3 and 60 x 12 -> 84.
    expect((orm.value, orm.detail), ('110 kg', 'from 100 kg × 3'));
    final vol = _rec(r, 'Best set volume');
    expect((vol.value, vol.workoutId), ('60 kg × 12 = 720 kg', 1));
    final reps = _rec(r, 'Most reps in one set');
    expect(
      (reps.value, reps.detail, reps.workoutId),
      ('12 reps', 'at 60 kg', 1),
    );
  });

  test('ties keep the earliest date regardless of input order', () {
    final r = exerciseRecords(SetType.weightReps, [
      (d3, [_s(3, d3, kg: 100, reps: 5)]),
      (d1, [_s(1, d1, kg: 100, reps: 5)]),
      (d2, [_s(2, d2, kg: 100, reps: 5)]),
    ]);
    expect(r.every((e) => e.workoutId == 1 && e.date == d1), isTrue);
  });

  test('warm-ups are ignored', () {
    final r = exerciseRecords(SetType.weightReps, [
      (d1, [_s(1, d1, kg: 200, reps: 20, warmup: true)]),
      (d2, [_s(2, d2, kg: 50, reps: 5)]),
    ]);
    expect(_rec(r, 'Heaviest weight').value, '50 kg × 5');
    expect(
      exerciseRecords(SetType.weightReps, [
        (d1, [_s(1, d1, kg: 200, reps: 20, warmup: true)]),
      ]),
      isEmpty,
    );
  });

  test('unit is applied to display values', () {
    final r = exerciseRecords(SetType.weightReps, [
      (d1, [_s(1, d1, kg: 100, reps: 1)]),
    ], unit: WeightUnit.lb);
    expect(_rec(r, 'Heaviest weight').value, '220.5 lb × 1');
    expect(_rec(r, 'Best set volume').value, '220.5 lb × 1 = 220.5 lb');
  });

  test('bodyweightReps: most reps and best added-weight set', () {
    final t = SetType.bodyweightReps;
    final r = exerciseRecords(t, [
      (d1, [_s(1, d1, reps: 20, type: t), _s(1, d1, kg: 10, reps: 5, type: t)]),
      (d2, [_s(2, d2, kg: 20, reps: 4, type: t)]),
    ]);
    expect(_rec(r, 'Most reps').value, '20 reps');
    expect(_rec(r, 'Most reps').detail, isNull);
    final added = _rec(r, 'Best added-weight set');
    expect((added.value, added.workoutId), ('+20 kg × 4', 2));
  });

  test('bodyweightReps without added weight has no added-weight record', () {
    final t = SetType.bodyweightReps;
    final r = exerciseRecords(t, [
      (d1, [_s(1, d1, reps: 10, type: t)]),
    ]);
    expect(r.map((e) => e.title), ['Most reps']);
  });

  test('timed: longest time', () {
    final t = SetType.timed;
    final r = exerciseRecords(t, [
      (d1, [_s(1, d1, seconds: 45, type: t)]),
      (d2, [_s(2, d2, seconds: 90, type: t)]),
    ]);
    expect(r.single.value, '1:30');
    expect(r.single.workoutId, 2);
  });

  test('assisted: lowest assistance wins, zero counts', () {
    final t = SetType.assisted;
    final r = exerciseRecords(t, [
      (d1, [_s(1, d1, kg: 30, reps: 8, type: t)]),
      (d2, [_s(2, d2, kg: 20, reps: 6, type: t)]),
    ]);
    expect(r.single.value, '20 kg × 6');
    final zero = exerciseRecords(t, [
      (d1, [_s(1, d1, kg: 0, reps: 3, type: t)]),
      (d2, [_s(2, d2, kg: 20, reps: 6, type: t)]),
    ]);
    expect(zero.single.value, '0 kg × 3');
  });

  test('no sessions gives no records', () {
    expect(exerciseRecords(SetType.timed, const []), isEmpty);
  });
}
