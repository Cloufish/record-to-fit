import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/prefill.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/units.dart';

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
    expect(
      prefillFor(setIndex: 0, lastSession: last, target: null).weightKg,
      80,
    );
    expect(
      prefillFor(setIndex: 5, lastSession: last, target: null).weightKg,
      80,
    );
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

  group('prefillWithProgression', () {
    const on = ProgressionSettings.defaults;
    final hit = [s(0, 80, 10), s(1, 80, 10), s(2, 80, 11)];

    ({SetValues values, ProgressionHint? hint}) run(
      List<WorkoutSet> last,
      RoutineExercise? target, {
      SetType type = SetType.weightReps,
      ProgressionSettings settings = on,
      WeightUnit unit = WeightUnit.kg,
      int setIndex = 0,
      String? category,
    }) => prefillWithProgression(
      category: category,
      setIndex: setIndex,
      lastSession: last,
      target: target,
      type: type,
      settings: settings,
      unit: unit,
    );

    WorkoutSet ts(int i, int seconds) => WorkoutSet(
      id: i,
      workoutId: 1,
      exerciseId: 'a',
      exerciseOrder: 0,
      setIndex: i,
      setType: SetType.timed,
      weightKg: null,
      reps: null,
      seconds: seconds,
      isWarmup: false,
      completedAt: DateTime(2026, 1, 1),
    );

    test('hitting 3 x 10 at 80 kg suggests 82.5 kg for every set', () {
      for (var i = 0; i < 4; i++) {
        final r = run(hit, t(reps: 10), setIndex: i);
        expect(r.values.weightKg, 82.5);
        expect(r.hint!.text, '↑ +2.5 kg — you hit 3 × 10 last time');
      }
      expect(run(hit, t(reps: 10), setIndex: 2).values.reps, 11);
    });

    test('one set short of the target gives no hint and normal prefill', () {
      final r = run([s(0, 80, 10), s(1, 80, 9), s(2, 80, 10)], t(reps: 10));
      expect(r.hint, isNull);
      expect(r.values.weightKg, 80);
    });

    test('fewer working sets than the routine plans gives no hint', () {
      final r = run([s(0, 80, 10), s(1, 80, 10)], t(reps: 10));
      expect(r.hint, isNull);
      expect(r.values.weightKg, 80);
    });

    test('no routine target gives no hint', () {
      final r = run(hit, null);
      expect(r.hint, isNull);
      expect(r.values.weightKg, 80);
    });

    test('a target without a rep goal gives no hint', () {
      expect(run(hit, t(weightKg: 60)).hint, isNull);
    });

    test('warm-ups are ignored', () {
      final r = run([s(9, 40, 3, warmup: true), ...hit], t(reps: 10));
      expect(r.values.weightKg, 82.5);
      expect(r.hint, isNotNull);
    });

    test('disabled gives no hint', () {
      final r = run(hit, t(reps: 10), settings: on.copyWith(enabled: false));
      expect(r.hint, isNull);
      expect(r.values.weightKg, 80);
    });

    test('bodyweight adds one rep', () {
      WorkoutSet bw(int i) => WorkoutSet(
        id: i,
        workoutId: 1,
        exerciseId: 'a',
        exerciseOrder: 0,
        setIndex: i,
        setType: SetType.bodyweightReps,
        weightKg: null,
        reps: 12,
        seconds: null,
        isWarmup: false,
        completedAt: DateTime(2026, 1, 1),
      );
      final r = run(
        [bw(0), bw(1), bw(2)],
        t(reps: 12),
        type: SetType.bodyweightReps,
      );
      expect(r.values.reps, 13);
      expect(r.hint!.text, '↑ +1 rep — you hit 3 × 12 last time');
    });

    test('timed adds five seconds', () {
      final r = run(
        [ts(0, 30), ts(1, 32), ts(2, 30)],
        t(seconds: 30),
        type: SetType.timed,
      );
      expect(r.values.seconds, 35);
      expect(r.hint!.text, '↑ +5 s — you hit 3 × 30 s last time');
      expect(
        run(
          [ts(0, 30), ts(1, 29), ts(2, 30)],
          t(seconds: 30),
          type: SetType.timed,
        ).hint,
        isNull,
      );
    });

    test(
      'no hint for cardio even when the target was met; long goals use m:ss',
      () {
        final met = [ts(0, 600), ts(1, 600), ts(2, 600)];
        final r = run(
          met,
          t(seconds: 600),
          type: SetType.timed,
          category: 'cardio',
        );
        expect(r.hint, isNull);
        expect(r.values.seconds, 600);
        final plank = run(
          [ts(0, 90), ts(1, 90), ts(2, 90)],
          t(seconds: 90),
          type: SetType.timed,
          category: 'strength',
        );
        expect(plank.hint!.text, '↑ +5 s — you hit 3 × 1:30 last time');
      },
    );

    test('assisted lowers the assistance and floors at 0', () {
      WorkoutSet as(int i, double w) => WorkoutSet(
        id: i,
        workoutId: 1,
        exerciseId: 'a',
        exerciseOrder: 0,
        setIndex: i,
        setType: SetType.assisted,
        weightKg: w,
        reps: 8,
        seconds: null,
        isWarmup: false,
        completedAt: DateTime(2026, 1, 1),
      );
      final r = run(
        [as(0, 20), as(1, 20), as(2, 20)],
        t(reps: 8),
        type: SetType.assisted,
      );
      expect(r.values.weightKg, 17.5);
      expect(r.hint!.text, '↓ −2.5 kg assistance — you hit 3 × 8 last time');

      final low = run(
        [as(0, 1), as(1, 1), as(2, 1)],
        t(reps: 8),
        type: SetType.assisted,
      );
      expect(low.values.weightKg, 0);
      expect(low.hint!.text, startsWith('↓ −1 kg assistance'));
    });

    test('lb users see the step in lb', () {
      final r = run(
        hit,
        t(reps: 10),
        unit: WeightUnit.lb,
        settings: ProgressionSettings(
          enabled: true,
          weightStepKg: ProgressionSettings.defaultLbStepKg,
        ),
      );
      expect(r.hint!.text, '↑ +5 lb — you hit 3 × 10 last time');
      expect(r.values.weightKg, closeTo(80 + 2.26796, 1e-4));
    });
  });
  test('prefill for a type ignores last-time sets of the other kind', () {
    final lastReps = [s(0, 80, 8)];
    final timedTarget = t(reps: 8, seconds: 45);
    final v = prefillFor(
      setIndex: 0,
      lastSession: lastReps,
      target: timedTarget,
      type: SetType.timed,
    );
    expect(v.seconds, 45, reason: 'seconds come from the target, not null');
    expect(
      prefillFor(
        setIndex: 0,
        lastSession: lastReps,
        target: timedTarget,
        type: SetType.weightReps,
      ).reps,
      8,
    );
  });
}
