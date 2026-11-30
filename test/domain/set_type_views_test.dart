import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/best_set.dart';
import 'package:record_to_fit/domain/bodyweight_load.dart';
import 'package:record_to_fit/domain/exercise_metrics.dart';
import 'package:record_to_fit/domain/exercise_records.dart';
import 'package:record_to_fit/domain/set_type.dart';

var _id = 1;

WorkoutSet _set(
  SetType type, {
  double? kg,
  int? reps,
  int? seconds,
  DateTime? at,
  bool warmup = false,
  String exercise = 'plank',
}) => WorkoutSet(
  id: _id++,
  workoutId: 1,
  exerciseId: exercise,
  exerciseOrder: 0,
  setIndex: 0,
  setType: type,
  weightKg: kg,
  reps: reps,
  seconds: seconds,
  isWarmup: warmup,
  completedAt: at ?? DateTime(2026, 11, 1),
);

Exercise _exercise(String name, {String category = 'strength'}) => Exercise(
  id: name,
  name: name,
  category: category,
  primaryMuscles: const [],
  secondaryMuscles: const [],
  instructions: const [],
  images: const [],
  setType: SetType.bodyweightReps,
  isCustom: false,
  archived: false,
);

void main() {
  // A plank logged as timed holds, then once as 20 reps.
  final mixed = <SessionSets>[
    (
      DateTime(2026, 11, 1),
      [_set(SetType.timed, seconds: 45), _set(SetType.timed, seconds: 30)],
    ),
    (DateTime(2026, 11, 8), [_set(SetType.bodyweightReps, reps: 20)]),
  ];

  group('set type views', () {
    test('timed view shows only seconds, reps view only reps', () {
      final timed = metricPerSession(
        SetType.timed,
        ExerciseMetric.longest,
        mixed,
      );
      expect(timed.map((b) => b.value), [45]);
      expect(
        metricPerSession(
          SetType.timed,
          ExerciseMetric.totalTime,
          mixed,
        ).map((b) => b.value),
        [75],
      );
      final reps = metricPerSession(
        SetType.bodyweightReps,
        ExerciseMetric.mostReps,
        mixed,
      );
      expect(reps.map((b) => b.value), [20]);
      expect(
        metricPerSession(
          SetType.bodyweightReps,
          ExerciseMetric.totalReps,
          mixed,
        ).map((b) => b.value),
        [20],
      );
    });

    test('records stay separate per type', () {
      final timed = exerciseRecords(SetType.timed, mixed);
      expect(timed.map((r) => r.title), ['Longest time']);
      expect(timed.single.workoutId, 1);
      final reps = exerciseRecords(SetType.bodyweightReps, mixed);
      expect(reps.map((r) => r.title), ['Most reps']);
      expect(reps.single.value, '20 reps');
    });

    test('types present, own type first; the choice falls back safely', () {
      expect(setTypesIn(mixed, SetType.bodyweightReps), [
        SetType.bodyweightReps,
        SetType.timed,
      ]);
      expect(setTypesIn(mixed, SetType.timed), [
        SetType.timed,
        SetType.bodyweightReps,
      ]);
      expect(viewSetType(SetType.timed, mixed, null), SetType.timed);
      expect(
        viewSetType(SetType.timed, mixed, SetType.bodyweightReps),
        SetType.bodyweightReps,
      );
      expect(
        viewSetType(SetType.timed, mixed, SetType.assisted),
        SetType.timed,
      );
      // The exercise own type has no data: the first type that has some.
      expect(
        viewSetType(SetType.weightReps, mixed, null),
        SetType.bodyweightReps,
      );
    });
  });

  group('load in charts and records', () {
    final pushUp = _exercise('Push-up');
    final history = [(DateTime(2026, 1, 1), 80.0)];
    double load(WorkoutSet s) =>
        setLoadKg(s, name: pushUp.name, category: 'strength', history: history);

    final sessions = <SessionSets>[
      (
        DateTime(2026, 11, 1),
        [
          _set(SetType.bodyweightReps, kg: 10, reps: 10),
          _set(SetType.bodyweightReps, kg: 0, reps: 20),
        ],
      ),
    ];

    test('best set uses the load, heaviest-weight style metrics do not', () {
      // Share 0.65 x 80 = 52 kg, so (52 + 10) x 10 = 620. The set without
      // added weight is not eligible for Best set.
      final best = metricPerSession(
        SetType.bodyweightReps,
        ExerciseMetric.bestSet,
        sessions,
        load: load,
      );
      expect(best.single.value, 620);
      expect(best.single.label, contains('+10 kg × 10'));
      // Most reps keeps using the logged reps.
      expect(
        metricPerSession(
          SetType.bodyweightReps,
          ExerciseMetric.mostReps,
          sessions,
          load: load,
        ).single.value,
        20,
      );
    });

    test('weight x reps charts and records are unchanged by the load', () {
      final bench = <SessionSets>[
        (
          DateTime(2026, 11, 1),
          [_set(SetType.weightReps, kg: 100, reps: 5, exercise: 'bench')],
        ),
      ];
      double benchLoad(WorkoutSet s) =>
          setLoadKg(s, name: 'Bench', category: 'strength', history: history);
      final heaviest = metricPerSession(
        SetType.weightReps,
        ExerciseMetric.heaviest,
        bench,
        load: benchLoad,
      );
      expect(heaviest.single.value, 100);
      expect(
        metricPerSession(
          SetType.weightReps,
          ExerciseMetric.bestVolume,
          bench,
          load: benchLoad,
        ).single.value,
        500,
      );
      final volume = exerciseRecords(
        SetType.weightReps,
        bench,
        load: benchLoad,
      ).firstWhere((r) => r.title == 'Best set volume');
      expect(volume.value, '100 kg × 5 = 500 kg');
    });

    test('best set volume record follows the load callback', () {
      final custom = exerciseRecords(SetType.weightReps, [
        (DateTime(2026, 11, 1), [_set(SetType.weightReps, kg: 10, reps: 10)]),
      ], load: (s) => 1234);
      expect(
        custom.firstWhere((r) => r.title == 'Best set volume').value,
        '10 kg × 10 = 1234 kg',
      );
    });
  });

  group('workout total volume', () {
    test('a 10-rep push-up at 80 kg body weight counts 520 kg', () {
      final pushUp = _exercise('Push-up');
      final bench = _exercise('Bench');
      final total = workoutVolumeKg(
        [
          (_set(SetType.bodyweightReps, reps: 10), pushUp),
          (_set(SetType.weightReps, kg: 100, reps: 5), bench),
          (_set(SetType.weightReps, kg: 20, reps: 10, warmup: true), bench),
        ],
        history: [(DateTime(2026, 1, 1), 80.0)],
      );
      // 0.65 x 80 x 10 + 100 x 5, warm-up excluded.
      expect(total, 1020);
      expect(
        workoutVolumeKg(
          [(_set(SetType.bodyweightReps, reps: 10), pushUp)],
          history: [(DateTime(2026, 1, 1), 80.0)],
        ),
        520,
      );
    });

    test('without body weight only the added weight counts', () {
      final pushUp = _exercise('Push-up');
      expect(
        workoutVolumeKg([
          (_set(SetType.bodyweightReps, kg: 10, reps: 10), pushUp),
        ]),
        100,
      );
    });
  });
}
