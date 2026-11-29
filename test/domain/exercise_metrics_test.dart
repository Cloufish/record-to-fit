import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/best_set.dart';
import 'package:record_to_fit/domain/exercise_metrics.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/units.dart';

WorkoutSet s(
  SetType type, {
  double? kg,
  int? reps,
  int? seconds,
  bool warmup = false,
}) => WorkoutSet(
  id: 0,
  workoutId: 1,
  exerciseId: 'x',
  exerciseOrder: 0,
  setIndex: 0,
  setType: type,
  weightKg: kg,
  reps: reps,
  seconds: seconds,
  isWarmup: warmup,
  completedAt: DateTime(2026),
);

WorkoutSet w(double kg, int reps, {bool warmup = false}) =>
    s(SetType.weightReps, kg: kg, reps: reps, warmup: warmup);

SessionBest sb(int day, double v) =>
    SessionBest(date: DateTime(2026, 11, day), value: v, label: '$v');

void main() {
  final d1 = DateTime(2026, 11, 1), d2 = DateTime(2026, 11, 8);

  group('metricPerSession', () {
    final sessions = [
      (d1, [w(60, 10), w(80, 5), w(100, 1, warmup: true)]),
      (d2, [w(70, 8), w(90, 3)]),
    ];

    test('heaviest weight', () {
      final r = metricPerSession(
        SetType.weightReps,
        ExerciseMetric.heaviest,
        sessions,
      );
      expect(r.map((p) => p.value), [80, 90]);
    });

    test('one rep max', () {
      final r = metricPerSession(
        SetType.weightReps,
        ExerciseMetric.oneRepMax,
        sessions,
      );
      expect(r.first.value, closeTo(80 * (1 + 5 / 30), 0.001));
      expect(r.last.value, closeTo(90 * (1 + 3 / 30), 0.001));
    });

    test('best volume is the best single working set, warm-ups ignored', () {
      final r = metricPerSession(
        SetType.weightReps,
        ExerciseMetric.bestVolume,
        sessions,
      );
      expect(r.map((p) => p.value), [600, 560]);
    });

    test('best volume converts to lb', () {
      final r = metricPerSession(
        SetType.weightReps,
        ExerciseMetric.bestVolume,
        [
          (d1, [w(45.359237, 2)]),
        ],
        unit: WeightUnit.lb,
      );
      expect(r.single.value, closeTo(200, 0.001));
    });

    test('number of reps is the working total per session', () {
      final r = metricPerSession(
        SetType.weightReps,
        ExerciseMetric.totalReps,
        sessions,
      );
      expect(r.map((p) => p.value), [15, 11]);
      expect(r.first.label, '15 reps');
    });

    test('sessions without usable sets are skipped', () {
      final r = metricPerSession(SetType.weightReps, ExerciseMetric.totalReps, [
        (d1, [w(100, 5, warmup: true)]),
      ]);
      expect(r, isEmpty);
    });
  });

  group('other set types', () {
    test('bodyweight most reps, total reps, best added-weight set', () {
      final sessions = [
        (
          d1,
          [
            s(SetType.bodyweightReps, kg: 0, reps: 12),
            s(SetType.bodyweightReps, kg: 10, reps: 5),
            s(SetType.bodyweightReps, kg: 5, reps: 6),
          ],
        ),
      ];
      expect(
        metricPerSession(
          SetType.bodyweightReps,
          ExerciseMetric.mostReps,
          sessions,
        ).single.value,
        12,
      );
      expect(
        metricPerSession(
          SetType.bodyweightReps,
          ExerciseMetric.totalReps,
          sessions,
        ).single.value,
        23,
      );
      final best = metricPerSession(
        SetType.bodyweightReps,
        ExerciseMetric.bestSet,
        sessions,
      ).single;
      expect(best.value, 50);
      expect(best.label, '+10 kg × 5');
    });

    test('timed longest and total', () {
      final sessions = [
        (d1, [s(SetType.timed, seconds: 45), s(SetType.timed, seconds: 60)]),
      ];
      expect(
        metricPerSession(
          SetType.timed,
          ExerciseMetric.longest,
          sessions,
        ).single.value,
        60,
      );
      final total = metricPerSession(
        SetType.timed,
        ExerciseMetric.totalTime,
        sessions,
      ).single;
      expect(total.value, 105);
      expect(total.label, '1:45');
    });

    test('assisted lowest assistance and reps', () {
      final sessions = [
        (
          d1,
          [
            s(SetType.assisted, kg: 30, reps: 8),
            s(SetType.assisted, kg: 20, reps: 6),
          ],
        ),
      ];
      expect(
        metricPerSession(
          SetType.assisted,
          ExerciseMetric.lowestAssist,
          sessions,
        ).single.value,
        20,
      );
      expect(
        metricPerSession(
          SetType.assisted,
          ExerciseMetric.totalReps,
          sessions,
        ).single.value,
        14,
      );
    });
  });

  group('metricsFor', () {
    test('lists the buttons per set type', () {
      expect(metricsFor(SetType.weightReps, const []), [
        ExerciseMetric.heaviest,
        ExerciseMetric.oneRepMax,
        ExerciseMetric.bestVolume,
        ExerciseMetric.totalReps,
      ]);
      expect(metricsFor(SetType.timed, const []), [
        ExerciseMetric.longest,
        ExerciseMetric.totalTime,
      ]);
      expect(metricsFor(SetType.assisted, const []), [
        ExerciseMetric.lowestAssist,
        ExerciseMetric.totalReps,
      ]);
    });

    test('best set only appears for bodyweight with added weight', () {
      expect(metricsFor(SetType.bodyweightReps, const []), [
        ExerciseMetric.mostReps,
        ExerciseMetric.totalReps,
      ]);
      final weighted = [
        (d1, [s(SetType.bodyweightReps, kg: 5, reps: 5)]),
      ];
      expect(metricsFor(SetType.bodyweightReps, weighted), [
        ExerciseMetric.mostReps,
        ExerciseMetric.totalReps,
        ExerciseMetric.bestSet,
      ]);
    });
  });

  group('personalRecords', () {
    test('points beating every earlier point; the first is not a PR', () {
      final pts = [sb(1, 50), sb(2, 60), sb(3, 55), sb(4, 60), sb(5, 70)];
      final prs = personalRecords(pts);
      expect(prs.map((p) => p.value), [60, 70]);
      expect(prs.contains(pts[1]), isTrue);
      expect(prs.contains(pts[3]), isFalse);
    });

    test('lower is better', () {
      final pts = [sb(1, 30), sb(2, 20), sb(3, 25), sb(4, 10)];
      expect(personalRecords(pts, lowerIsBetter: true).map((p) => p.value), [
        20,
        10,
      ]);
    });

    test('lowestAssist is lower-is-better, others are not', () {
      expect(ExerciseMetric.lowestAssist.lowerIsBetter, isTrue);
      expect(ExerciseMetric.heaviest.lowerIsBetter, isFalse);
    });
  });

  group('withinRange', () {
    final now = DateTime(2026, 11, 29);
    final pts = [
      SessionBest(date: DateTime(2026, 1, 1), value: 1, label: ''),
      SessionBest(date: DateTime(2026, 7, 1), value: 2, label: ''),
      SessionBest(date: DateTime(2026, 10, 15), value: 3, label: ''),
    ];

    test('keeps points inside the window', () {
      expect(withinRange(pts, 13, now).map((p) => p.value), [3]);
      expect(withinRange(pts, 26, now).map((p) => p.value), [2, 3]);
      expect(withinRange(pts, 52, now).map((p) => p.value), [1, 2, 3]);
    });

    test('null weeks keeps everything', () {
      expect(withinRange(pts, null, now), pts);
    });
  });
}
