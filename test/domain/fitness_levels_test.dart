import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/fitness_levels.dart';
import 'package:record_to_fit/domain/routine_phase.dart';
import 'package:record_to_fit/domain/set_type.dart';

final asOf = DateTime(2026, 11, 29, 12);

DateTime ago(int days) => DateTime(2026, 11, 29 - days, 9);

LoggedSetFull wr(
  String id,
  int daysAgo,
  double kg,
  int reps, {
  bool warmup = false,
}) => LoggedSetFull(
  exerciseId: id,
  category: 'strength',
  setType: SetType.weightReps,
  weightKg: kg,
  reps: reps,
  isWarmup: warmup,
  completedAt: ago(daysAgo),
);

LoggedSetFull bw(String id, int daysAgo, int reps) => LoggedSetFull(
  exerciseId: id,
  category: 'strength',
  setType: SetType.bodyweightReps,
  reps: reps,
  completedAt: ago(daysAgo),
);

LoggedSetFull timed(
  String id,
  int daysAgo,
  int seconds, {
  String category = 'strength',
}) => LoggedSetFull(
  exerciseId: id,
  category: category,
  setType: SetType.timed,
  seconds: seconds,
  completedAt: ago(daysAgo),
);

Map<FitnessComponent, ComponentLevel> run(
  List<LoggedSetFull> sets, {
  List<(DateTime, double)> bodyFat = const [],
  List<BodyFatSeries> sources = const [],
  Map<String, Set<RoutinePhase>> tags = const {},
  DateTime? at,
}) => computeLevels(
  asOf: at ?? asOf,
  sets: sets,
  bodyFat: [
    if (bodyFat.isNotEmpty) BodyFatSeries(BodyFatSource.tape, bodyFat),
    ...sources,
  ],
  phaseTags: tags,
);

int? level(Map<FitnessComponent, ComponentLevel> m, FitnessComponent c) =>
    m[c]!.level;

void main() {
  group('strength', () {
    test('+20 percent e1RM gives 60', () {
      final r = run([wr('sq', 100, 100, 5), wr('sq', 3, 120, 5)]);
      expect(level(r, FitnessComponent.strength), 60);
    });

    test('-50 percent gives 25', () {
      final r = run([wr('sq', 100, 100, 5), wr('sq', 3, 50, 5)]);
      expect(level(r, FitnessComponent.strength), 25);
    });

    test('exercise present in only one window is ignored', () {
      final r = run([
        wr('sq', 100, 100, 5),
        wr('sq', 3, 120, 5),
        wr('curl', 3, 500, 5),
        wr('row', 100, 1, 5),
      ]);
      expect(level(r, FitnessComponent.strength), 60);
    });

    test('average of per-exercise relative change', () {
      final r = run([
        wr('a', 100, 100, 5),
        wr('a', 3, 120, 5), // +20 %
        wr('b', 100, 100, 5),
        wr('b', 3, 100, 5), // 0 %
      ]);
      expect(level(r, FitnessComponent.strength), 55);
    });

    test('warm-ups and non weightReps sets are ignored', () {
      final r = run([
        wr('sq', 100, 100, 5),
        wr('sq', 3, 120, 5),
        wr('sq', 2, 500, 5, warmup: true),
        bw('pu', 2, 30),
      ]);
      expect(level(r, FitnessComponent.strength), 60);
    });

    test('no data in base window means not enough data', () {
      final r = run([wr('sq', 3, 120, 5)]);
      expect(level(r, FitnessComponent.strength), isNull);
      expect(r[FitnessComponent.strength]!.reason, 'Not enough data yet');
    });

    test('result is clamped to 0..100', () {
      final r = run([wr('sq', 100, 100, 5), wr('sq', 3, 300, 5)]);
      expect(level(r, FitnessComponent.strength), 100);
    });

    test('a set above 8 reps does not count as strength activity', () {
      final r = run([
        wr('sq', 100, 100, 5),
        wr('sq', 40, 100, 5),
        wr('sq', 5, 100, 10),
      ]);
      expect(r[FitnessComponent.strength]!.daysSinceActivity, 40);
      expect(r[FitnessComponent.strength]!.stale, isTrue);
    });
  });

  group('decay and anchoring', () {
    test('trained within 14 days: no decay', () {
      final r = run([wr('sq', 104, 100, 5), wr('sq', 14, 120, 5)]);
      expect(level(r, FitnessComponent.strength), 60);
      expect(r[FitnessComponent.strength]!.stale, isFalse);
    });

    test('21 days ago loses 5 points and keeps the lapsed level', () {
      final r = run([wr('sq', 130, 100, 5), wr('sq', 21, 120, 5)]);
      final s = r[FitnessComponent.strength]!;
      expect(s.level, 55);
      expect(s.stale, isTrue);
      expect(s.daysSinceActivity, 21);
    });

    test('35 days ago loses 15 points', () {
      final r = run([wr('sq', 144, 100, 5), wr('sq', 35, 120, 5)]);
      expect(level(r, FitnessComponent.strength), 45);
    });

    test('prorated by day', () {
      final r = run([wr('sq', 118, 100, 5), wr('sq', 28, 100, 5)]);
      // since 28 -> decay 5 * 14 / 7 = 10 -> 40
      expect(level(r, FitnessComponent.strength), 40);
    });

    test('floors at 0 and keeps fading', () {
      final far = run([wr('sq', 300, 100, 5), wr('sq', 200, 100, 5)]);
      expect(level(far, FitnessComponent.strength), 0);
    });

    test('never trained: not enough data on every axis', () {
      final r = run([]);
      for (final c in FitnessComponent.values) {
        expect(r[c]!.level, isNull);
        expect(r[c]!.reason, 'Not enough data yet');
      }
    });

    test('one month ago outline uses asOf minus 30', () {
      final sets = [
        wr('sq', 125, 100, 5),
        wr('sq', 100, 100, 5),
        wr('sq', 35, 110, 5),
        wr('sq', 3, 130, 5),
      ];
      final past = run(sets, at: asOf.subtract(const Duration(days: 30)));
      expect(level(past, FitnessComponent.strength), 55);
      expect(level(run(sets), FitnessComponent.strength), 65);
    });

    test('sets after asOf are ignored', () {
      final r = run([
        wr('sq', 130, 100, 5),
        wr('sq', 3, 120, 5),
      ], at: asOf.subtract(const Duration(days: 30)));
      expect(level(r, FitnessComponent.strength), isNull);
    });
  });

  group('endurance', () {
    test('more reps at the same weight improves', () {
      final r = run([wr('sq', 100, 60, 12), wr('sq', 3, 60, 18)]);
      expect(level(r, FitnessComponent.endurance), 75);
    });

    test('weight floor: more reps at lower weight does not count', () {
      final r = run([
        wr('sq', 100, 60, 12),
        wr('sq', 3, 40, 30),
        bw('pu', 100, 10),
        bw('pu', 3, 10),
      ]);
      expect(level(r, FitnessComponent.endurance), 50);
      final alone = run([wr('sq', 100, 60, 12), wr('sq', 3, 40, 30)]);
      expect(level(alone, FitnessComponent.endurance), isNull);
    });

    test('heavier weight with at least 12 reps counts', () {
      final same = run([wr('sq', 100, 60, 12), wr('sq', 3, 70, 12)]);
      expect(level(same, FitnessComponent.endurance), 50);
      final more = run([wr('sq', 100, 60, 12), wr('sq', 3, 70, 15)]);
      expect(level(more, FitnessComponent.endurance), 63);
    });

    test('weighted sets under 12 reps never count', () {
      final r = run([wr('sq', 100, 60, 10), wr('sq', 3, 60, 11)]);
      expect(level(r, FitnessComponent.endurance), isNull);
    });

    test('bodyweight reps of any count', () {
      final r = run([bw('pu', 100, 10), bw('pu', 3, 15)]);
      expect(level(r, FitnessComponent.endurance), 75);
    });

    test('plank hold uses the longest per window', () {
      final r = run([
        timed('plank', 100, 60),
        timed('plank', 99, 40),
        timed('plank', 3, 90),
      ]);
      expect(level(r, FitnessComponent.endurance), 75);
    });

    test('cardio, stretching and cool-down holds are excluded', () {
      final r = run(
        [
          timed('row', 100, 600, category: 'cardio'),
          timed('row', 3, 1200, category: 'cardio'),
          timed('st', 100, 30, category: 'stretching'),
          timed('st', 3, 60, category: 'stretching'),
          timed('cd', 100, 30),
          timed('cd', 3, 60),
        ],
        tags: {
          'cd': {RoutinePhase.cooldown},
        },
      );
      expect(level(r, FitnessComponent.endurance), isNull);
    });

    test('overlap: a heavy 12-rep set feeds strength and endurance', () {
      final r = run([
        wr('dl', 100, 100, 12),
        wr('dl', 3, 100, 12),
        wr('bp', 100, 100, 5),
        wr('bp', 3, 120, 5), // +20 %
      ]);
      // dl (12 reps) feeds strength too: mean of +0 % and +20 % -> 55
      expect(level(r, FitnessComponent.strength), 55);
      expect(level(r, FitnessComponent.endurance), 50);
    });
  });

  group('cardio', () {
    test('doubling the minutes per week gives 100', () {
      final r = run([
        timed('row', 100, 600, category: 'cardio'),
        timed('row', 3, 1200, category: 'cardio'),
      ]);
      final c = r[FitnessComponent.cardio]!;
      expect(c.level, 100);
      expect(c.baseValue, closeTo(2.5, 1e-9)); // 10 min over 4 weeks
      expect(c.nowValue, closeTo(5, 1e-9));
    });

    test('sums across sets and exercises', () {
      final r = run([
        timed('row', 100, 600, category: 'cardio'),
        timed('row', 101, 600, category: 'cardio'),
        timed('bike', 3, 900, category: 'cardio'),
        timed('bike', 4, 600, category: 'cardio'),
      ]);
      expect(level(r, FitnessComponent.cardio), 63);
    });

    test('a cardio set without seconds is activity but adds nothing', () {
      final r = run([
        timed('row', 100, 600, category: 'cardio'),
        timed('row', 3, 600, category: 'cardio'),
        LoggedSetFull(
          exerciseId: 'x',
          category: 'cardio',
          setType: SetType.timed,
          completedAt: ago(2),
        ),
      ]);
      expect(level(r, FitnessComponent.cardio), 50);
      expect(r[FitnessComponent.cardio]!.daysSinceActivity, 2);
    });

    test('non-cardio never feeds cardio', () {
      final r = run([wr('sq', 100, 60, 5), wr('sq', 3, 60, 5)]);
      expect(level(r, FitnessComponent.cardio), isNull);
    });
  });

  group('window edges', () {
    LoggedSetFull cardio(int daysAgo) =>
        timed('row', daysAgo, 600, category: 'cardio');

    test('now window covers days 0..27 only', () {
      final inside = run([cardio(100), cardio(3), cardio(27)]);
      expect(level(inside, FitnessComponent.cardio), 100);
      final outside = run([cardio(100), cardio(3), cardio(28)]);
      expect(level(outside, FitnessComponent.cardio), 50);
    });

    test('base window covers days 90..117 only', () {
      for (final (day, counts) in [
        (89, false),
        (90, true),
        (117, true),
        (118, false),
      ]) {
        final r = run([cardio(day), cardio(3), cardio(2)]);
        expect(
          level(r, FitnessComponent.cardio),
          counts ? 100 : isNull,
          reason: 'base set $day days ago',
        );
      }
    });
  });

  group('flexibility', () {
    test('stretching, cool-down tagged and rep sets at 30 s', () {
      final r = run(
        [
          timed('st', 100, 60, category: 'stretching'),
          timed('st', 100, 60, category: 'stretching'),
          timed('cd', 3, 90),
          for (var i = 0; i < 2; i++)
            LoggedSetFull(
              exerciseId: 'st2',
              category: 'stretching',
              setType: SetType.bodyweightReps,
              reps: 10,
              completedAt: ago(3),
            ),
        ],
        tags: {
          'cd': {RoutinePhase.cooldown},
        },
      );
      final f = r[FitnessComponent.flexibility]!;
      // base 120 s, now 150 s: +25 % -> 62.5 rounds to 63
      expect(f.level, 63);
      expect(f.nowValue, closeTo(2.5 / 4, 1e-9));
    });

    test('a timed stretch set without seconds counts 0, a rep set 30 s', () {
      LoggedSetFull stretch(int day, SetType type, {int? seconds}) =>
          LoggedSetFull(
            exerciseId: 'st',
            category: 'stretching',
            setType: type,
            seconds: seconds,
            completedAt: ago(day),
          );
      final r = run([
        stretch(100, SetType.timed, seconds: 60),
        stretch(3, SetType.timed), // adds 0
        stretch(2, SetType.bodyweightReps), // adds 30 s
        stretch(1, SetType.bodyweightReps), // adds 30 s
      ]);
      expect(level(r, FitnessComponent.flexibility), 50); // 60 s vs 60 s
    });

    test('warm-up flagged stretching counts', () {
      final r = run([
        timed('st', 100, 60, category: 'stretching'),
        LoggedSetFull(
          exerciseId: 'st',
          category: 'stretching',
          setType: SetType.timed,
          seconds: 60,
          isWarmup: true,
          completedAt: ago(3),
        ),
      ]);
      expect(level(r, FitnessComponent.flexibility), 50);
    });
  });

  group('body fat', () {
    DateTime d(int n) => DateTime(2026, 11, 29 - n);

    test('lower body fat gives a level above 50', () {
      final r = run([], bodyFat: [(d(100), 20.0), (d(2), 18.0)]);
      expect(level(r, FitnessComponent.bodyFat), 55);
      expect(r[FitnessComponent.bodyFat]!.stale, isFalse);
    });

    test('higher body fat gives a level below 50', () {
      final r = run([], bodyFat: [(d(100), 20.0), (d(2), 22.0)]);
      expect(level(r, FitnessComponent.bodyFat), 45);
    });

    test('the most recent estimate in each window is used', () {
      final r = run(
        [],
        bodyFat: [(d(117), 30.0), (d(95), 20.0), (d(20), 25.0), (d(10), 18.0)],
      );
      expect(level(r, FitnessComponent.bodyFat), 55);
    });

    test('older than 14 days is stale without decay', () {
      final r = run([], bodyFat: [(d(100), 20.0), (d(20), 18.0)]);
      final b = r[FitnessComponent.bodyFat]!;
      expect(b.level, 55);
      expect(b.stale, isTrue);
      expect(b.daysSinceActivity, 20);
    });

    test('a missing window is not enough data', () {
      expect(
        level(run([], bodyFat: [(d(2), 18.0)]), FitnessComponent.bodyFat),
        isNull,
      );
      expect(
        level(run([], bodyFat: [(d(100), 18.0)]), FitnessComponent.bodyFat),
        isNull,
      );
      expect(level(run([]), FitnessComponent.bodyFat), isNull);
    });

    test('entries after asOf are ignored', () {
      final r = run([], bodyFat: [(d(100), 20.0), (d(-2), 10.0)]);
      expect(level(r, FitnessComponent.bodyFat), isNull);
    });

    group('sources', () {
      BodyFatSeries entered(List<(DateTime, double)> p) =>
          BodyFatSeries(BodyFatSource.entered, p);
      BodyFatSeries tape(List<(DateTime, double)> p) =>
          BodyFatSeries(BodyFatSource.tape, p);
      BodyFatSeries waist(List<(DateTime, double)> p) =>
          BodyFatSeries(BodyFatSource.waist, p);

      test('entered % wins over tape and waist, whatever the list order', () {
        final r = run(
          [],
          sources: [
            waist([(d(100), 90.0), (d(2), 80.0)]),
            tape([(d(100), 20.0), (d(2), 10.0)]),
            entered([(d(100), 20.0), (d(2), 18.0)]),
          ],
        );
        final b = r[FitnessComponent.bodyFat]!;
        expect(b.level, 55);
        expect(b.source, BodyFatSource.entered);
      });

      test('entered only now falls back to the tape estimate for both', () {
        final r = run(
          [],
          sources: [
            entered([(d(2), 15.0)]),
            tape([(d(100), 20.0), (d(3), 18.0)]),
          ],
        );
        final b = r[FitnessComponent.bodyFat]!;
        expect(b.source, BodyFatSource.tape);
        expect(b.nowValue, 18.0);
        expect(b.baseValue, 20.0);
        expect(b.level, 55);
      });

      test('waist-only proxy: lower waist raises the level', () {
        final r = run(
          [],
          sources: [
            waist([(d(100), 100.0), (d(5), 90.0)]),
          ],
        );
        final b = r[FitnessComponent.bodyFat]!;
        expect(b.level, 55);
        expect(b.source, BodyFatSource.waist);
        expect(b.nowValue, 90.0);
      });

      test('stale is judged on the chosen source only', () {
        final r = run(
          [],
          sources: [
            entered([(d(100), 20.0), (d(20), 18.0)]),
            waist([(d(100), 90.0), (d(1), 89.0)]),
          ],
        );
        final b = r[FitnessComponent.bodyFat]!;
        expect(b.source, BodyFatSource.entered);
        expect(b.stale, isTrue);
        expect(b.daysSinceActivity, 20);
      });

      test('no source with both windows is not enough data', () {
        final r = run(
          [],
          sources: [
            entered([(d(2), 18.0)]),
            tape([(d(100), 20.0)]),
          ],
        );
        final b = r[FitnessComponent.bodyFat]!;
        expect(b.level, isNull);
        expect(b.reason, notEnoughData);
        expect(b.source, isNull);
      });

      test('labels name the source', () {
        expect(BodyFatSource.entered.label, 'from body fat %');
        expect(BodyFatSource.tape.label, 'from tape estimate');
        expect(BodyFatSource.waist.label, 'from waist size');
      });
    });
  });
}
