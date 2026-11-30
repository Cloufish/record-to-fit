import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/achievements.dart';
import 'package:record_to_fit/domain/plan.dart';
import 'package:record_to_fit/domain/routine_phase.dart';
import 'package:record_to_fit/domain/set_type.dart';

var _nextId = 1;

Exercise ex(
  String id, {
  String category = 'strength',
  List<String> primary = const ['chest'],
}) => Exercise(
  id: id,
  name: id,
  category: category,
  primaryMuscles: primary,
  secondaryMuscles: const [],
  instructions: const [],
  images: const [],
  setType: SetType.weightReps,
  isCustom: false,
  archived: false,
);

/// One finished session on [day] with its sets.
class Sess {
  Sess(this.day, this.sets, {this.finished = true}) : id = _nextId++;
  final DateTime day;
  final int id;
  final bool finished;
  final List<(WorkoutSet, Exercise)> sets;
}

(WorkoutSet, Exercise) lift(
  Exercise e,
  double kg,
  int reps, {
  bool warmup = false,
}) => (
  WorkoutSet(
    id: _nextId++,
    workoutId: 0,
    exerciseId: e.id,
    exerciseOrder: 0,
    setIndex: 0,
    setType: SetType.weightReps,
    weightKg: kg,
    reps: reps,
    seconds: null,
    isWarmup: warmup,
    completedAt: DateTime(2026),
    rpe: null,
  ),
  e,
);

(WorkoutSet, Exercise) timed(Exercise e, int seconds) => (
  WorkoutSet(
    id: _nextId++,
    workoutId: 0,
    exerciseId: e.id,
    exerciseOrder: 0,
    setIndex: 0,
    setType: SetType.timed,
    weightKg: null,
    reps: null,
    seconds: seconds,
    isWarmup: false,
    completedAt: DateTime(2026),
    rpe: null,
  ),
  e,
);

final bench = ex('Barbell_Bench_Press_-_Medium_Grip');
final squat = ex('Barbell_Full_Squat', primary: ['quadriceps']);
final deadlift = ex('Barbell_Deadlift', primary: ['lower back']);

AchievementHistory hist(
  List<Sess> sessions, {
  List<(DateTime, double)> bodyWeights = const [],
  List<(DateTime, int)> streak = const [],
  Map<String, Set<RoutinePhase>> tags = const {},
}) {
  final workouts = <Workout>[];
  final sets = <(WorkoutSet, Exercise)>[];
  for (final s in sessions) {
    workouts.add(
      Workout(
        id: s.id,
        startedAt: s.day.add(const Duration(hours: 10)),
        finishedAt: s.finished ? s.day.add(const Duration(hours: 11)) : null,
      ),
    );
    for (final (set, e) in s.sets) {
      sets.add((set.copyWith(workoutId: s.id), e));
    }
  }
  return AchievementHistory(
    workouts: workouts,
    sets: sets,
    bodyWeights: bodyWeights,
    streakSeries: streak,
    phaseTags: tags,
  );
}

Sess day(int m, int d, [List<(WorkoutSet, Exercise)>? sets]) =>
    Sess(DateTime(2026, m, d), sets ?? [lift(bench, 50, 10)]);

DateTime d(int m, int dd) => DateTime(2026, m, dd);

void main() {
  group('catalogue', () {
    test('ids are unique and every definition is complete', () {
      final ids = achievementCatalogue.map((a) => a.id).toList();
      expect(ids.toSet().length, ids.length);
      expect(ids, contains('workouts_250'));
      expect(ids, contains('stretching_20'));
      for (final a in achievementCatalogue) {
        expect(a.title, isNotEmpty);
        expect(a.description, isNotEmpty);
        expect(a.threshold, greaterThan(0));
      }
      expect(achievementCatalogue.length, 33);
    });

    test('tiers: three levels bronze..gold, four add platinum', () {
      Tier? t(String id) => achievementById(id)!.tier;
      expect(t('weeks_4'), Tier.bronze);
      expect(t('weeks_26'), Tier.gold);
      expect(t('workouts_250'), Tier.platinum);
      expect(t('workouts_1'), Tier.bronze);
      expect(t(idBench), isNull);
    });
  });

  test('an empty history earns nothing and shows zero progress', () {
    final r = evaluate(hist(const []));
    expect(r.length, achievementCatalogue.length);
    for (final e in r.values) {
      expect(e.earnedOn, isNull);
      expect(e.progress, 0);
    }
    expect(r['workouts_25']!.label, '0/25');
  });

  group('workouts', () {
    final sessions = [for (var i = 1; i <= 26; i++) day(1, i)];

    test('earned on the date of the session that crossed the threshold', () {
      final r = evaluate(hist(sessions));
      expect(r['workouts_1']!.earnedOn, d(1, 1));
      expect(r['workouts_25']!.earnedOn, d(1, 25));
      expect(r['workouts_100']!.earnedOn, isNull);
      expect(r['workouts_100']!.progress, closeTo(0.26, 1e-9));
      expect(r['workouts_100']!.label, '26/100');
    });

    test('unfinished and warm-up-only workouts do not count', () {
      final r = evaluate(
        hist([
          Sess(d(1, 1), [lift(bench, 50, 10)], finished: false),
          Sess(d(1, 2), [lift(bench, 20, 10, warmup: true)]),
        ]),
      );
      expect(r['workouts_1']!.earnedOn, isNull);
    });
  });

  group('streak', () {
    test('uses the first day the streak reached the threshold', () {
      final r = evaluate(
        hist(const [], streak: [(d(2, 1), 3), (d(2, 2), 5), (d(2, 3), 6)]),
      );
      expect(r['streak_5']!.earnedOn, d(2, 2));
      expect(r['streak_10']!.earnedOn, isNull);
      expect(r['streak_10']!.label, '6/10');
    });

    test('a streak that later broke still counts as reached', () {
      final r = evaluate(hist(const [], streak: [(d(2, 1), 5), (d(2, 2), 1)]));
      expect(r['streak_5']!.earnedOn, d(2, 1));
    });

    test('streakSeries replays the streak per trained day', () {
      final days = [
        for (var i = 0; i < 6; i++)
          DayPlan(date: DateTime(2026, 3, 2 + i), planned: true),
      ];
      final series = streakSeries(
        days: days,
        trainedCounts: {
          for (var i = 0; i < 5; i++) DateTime(2026, 3, 2 + i): 1,
        },
      );
      expect(series.map((e) => e.$2).toList(), [1, 2, 3, 4, 5]);
      expect(series.last.$1, DateTime(2026, 3, 6));
    });
  });

  group('weeks in a row', () {
    test('four consecutive weeks, dated by the first session of week four', () {
      final r = evaluate(
        hist([
          day(11, 3), // Tue week of Nov 2
          day(11, 12), // Thu week of Nov 9
          day(11, 17), // Tue week of Nov 16
          day(11, 25), // Wed week of Nov 23
          day(11, 27), // same week
        ]),
      );
      expect(r['weeks_4']!.earnedOn, d(11, 25));
      expect(r['weeks_12']!.label, '4/12');
    });

    test('a missed week resets the run', () {
      final r = evaluate(
        hist([day(11, 3), day(11, 10), day(11, 24), day(12, 1)]),
      );
      expect(r['weeks_4']!.earnedOn, isNull);
      expect(r['weeks_4']!.label, '2/4');
    });
  });

  group('personal records', () {
    test('only strictly better sessions count, across exercises', () {
      final r = evaluate(
        hist([
          day(11, 1, [lift(bench, 60, 5), lift(squat, 80, 5)]),
          day(11, 3, [lift(bench, 65, 5), lift(squat, 80, 5)]),
          day(11, 5, [lift(bench, 62, 5), lift(squat, 90, 5)]),
          day(11, 7, [lift(bench, 70, 5)]),
        ]),
      );
      // bench: 65 (Nov 3), 70 (Nov 7); squat: 90 (Nov 5).
      expect(r['prs_1']!.earnedOn, d(11, 3));
      expect(r['prs_10']!.label, '3/10');
      expect(r['prs_10']!.earnedOn, isNull);
    });

    test('warm-up sets are ignored', () {
      final r = evaluate(
        hist([
          day(11, 1, [lift(bench, 60, 5)]),
          day(11, 3, [lift(bench, 100, 5, warmup: true), lift(bench, 55, 5)]),
        ]),
      );
      expect(r['prs_1']!.earnedOn, isNull);
    });
  });

  group('body-weight-relative lifts', () {
    test('hidden until a body weight is logged', () {
      final r = evaluate(
        hist([
          day(11, 1, [lift(bench, 100, 1)]),
        ]),
      );
      expect(r[idBench]!.hidden, isTrue);
      expect(r[idBench]!.earnedOn, isNull);
      expect(r[idSquat]!.hidden, isTrue);
    });

    test('earned when e1RM reaches the ratio of the latest body weight', () {
      final r = evaluate(
        hist(
          [
            day(11, 1, [lift(bench, 70, 1), lift(squat, 100, 1)]),
            day(11, 8, [lift(bench, 80, 1), lift(squat, 105, 1)]),
          ],
          bodyWeights: [(d(10, 20), 80)],
        ),
      );
      expect(r[idBench]!.hidden, isFalse);
      expect(r[idBench]!.earnedOn, d(11, 8)); // 80 >= 1.0 x 80
      expect(r[idBench]!.progress, 1);
      expect(r[idSquat]!.earnedOn, isNull); // needs 120
      expect(r[idSquat]!.label, '87 %'); // 105 / 120
      expect(r[idDeadlift]!.label, '0 %');
    });

    test('uses the body weight at the time of the session', () {
      final r = evaluate(
        hist(
          [
            day(11, 1, [lift(bench, 80, 1)]),
          ],
          // 80 kg then, 100 kg now: earned back then, kept earned.
          bodyWeights: [(d(10, 1), 80), (d(11, 20), 100)],
        ),
      );
      expect(r[idBench]!.earnedOn, d(11, 1));
    });

    test('e1RM uses reps: 60 kg x 10 is about 80 kg', () {
      final r = evaluate(
        hist(
          [
            day(11, 1, [lift(bench, 60, 10)]),
          ],
          bodyWeights: [(d(10, 1), 80)],
        ),
      );
      expect(r[idBench]!.earnedOn, d(11, 1));
    });

    test('other lifts do not count', () {
      final r = evaluate(
        hist(
          [
            day(11, 1, [lift(ex('Dumbbell_Bench_Press'), 200, 1)]),
          ],
          bodyWeights: [(d(10, 1), 80)],
        ),
      );
      expect(r[idBench]!.earnedOn, isNull);
    });
  });

  group('lifetime totals', () {
    test('tonnes moved, warm-ups excluded, dated by crossing session', () {
      final r = evaluate(
        hist([
          day(11, 1, [lift(bench, 100, 5), lift(bench, 200, 10, warmup: true)]),
          day(11, 2, [lift(bench, 100, 5)]),
          day(11, 3, [lift(bench, 100, 5)]),
        ]),
      );
      // 500 kg per session: 1 t reached on Nov 3 (1.5 t total).
      expect(r['tonnes_1']!.earnedOn, d(11, 2));
      expect(r['tonnes_10']!.label, '1.5/10 t');
    });

    test('cardio hours count timed cardio seconds only', () {
      final run = ex('run', category: 'cardio');
      final r = evaluate(
        hist([
          day(11, 1, [timed(run, 1800), lift(bench, 50, 10)]),
          day(11, 2, [timed(run, 1800)]),
        ]),
      );
      expect(r['cardio_1']!.earnedOn, d(11, 2));
      expect(r['cardio_10']!.label, '1/10 h');
    });

    test('stretching: timed seconds, untimed sets 30 s, cool-down tagged', () {
      final stretch = ex('stretch', category: 'stretching');
      final cool = ex('cool');
      final r = evaluate(
        hist(
          [
            day(11, 1, [timed(stretch, 3000), timed(cool, 600)]),
            day(11, 2, [for (var i = 0; i < 20; i++) lift(stretch, 0, 1)]),
          ],
          tags: {
            'cool': {RoutinePhase.cooldown},
          },
        ),
      );
      // 3600 s on Nov 1 already.
      expect(r['stretching_1']!.earnedOn, d(11, 1));
      expect(r['stretching_5']!.label, '1.2/5 h'); // 3600 + 600 s / 3600
    });
  });

  group('variety', () {
    test('distinct exercises reached on the right day', () {
      final r = evaluate(
        hist([
          day(11, 1, [for (var i = 0; i < 6; i++) lift(ex('a$i'), 20, 5)]),
          day(11, 2, [for (var i = 3; i < 12; i++) lift(ex('a$i'), 20, 5)]),
        ]),
      );
      expect(r['exercises_10']!.earnedOn, d(11, 2));
      expect(r['exercises_25']!.label, '12/25');
    });

    test('all ten major groups inside one calendar week', () {
      final groups = [
        'chest',
        'lats',
        'shoulders',
        'biceps',
        'triceps',
        'abdominals',
        'quadriceps',
        'hamstrings',
        'glutes',
        'calves',
      ];
      Sess s(int dd, Iterable<String> ms) => day(11, dd, [
        for (final m in ms) lift(ex('x_$m', primary: [m]), 40, 8),
      ]);
      final split = evaluate(
        hist([
          s(2, groups.take(5)), // Mon, week of Nov 2
          s(10, groups.skip(5)), // next week
        ]),
      );
      expect(split[idWholeBodyWeek]!.earnedOn, isNull);
      expect(split[idWholeBodyWeek]!.label, '5/10');

      final one = evaluate(hist([s(3, groups.take(5)), s(5, groups.skip(5))]));
      expect(one[idWholeBodyWeek]!.earnedOn, d(11, 5));
    });

    test('warm-up and cool-down in the same workout', () {
      final tags = {
        'wu': {RoutinePhase.warmup},
        'cd': {RoutinePhase.cooldown},
      };
      final r = evaluate(
        hist([
          day(11, 1, [lift(ex('wu'), 10, 10)]),
          day(11, 2, [lift(ex('cd'), 10, 10)]),
          day(11, 3, [lift(ex('wu'), 10, 10), lift(ex('cd'), 10, 10)]),
        ], tags: tags),
      );
      expect(r[idWarmupCooldown]!.earnedOn, d(11, 3));
    });

    test('warm-up and cool-down only in separate workouts is not enough', () {
      final r = evaluate(
        hist(
          [
            day(11, 1, [lift(ex('wu'), 10, 10)]),
            day(11, 2, [lift(ex('cd'), 10, 10)]),
          ],
          tags: {
            'wu': {RoutinePhase.warmup},
            'cd': {RoutinePhase.cooldown},
          },
        ),
      );
      expect(r[idWarmupCooldown]!.earnedOn, isNull);
      expect(r[idWarmupCooldown]!.label, '1/2');
    });
  });
}
