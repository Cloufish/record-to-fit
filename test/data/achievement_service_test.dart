import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/achievement_service.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/measurement_repo.dart';
import 'package:record_to_fit/data/plan_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/data/workout_repo.dart';
import 'package:record_to_fit/domain/plan.dart';
import 'package:record_to_fit/domain/set_type.dart';

void main() {
  late AppDatabase db;
  late SettingsRepo settings;
  late WorkoutRepo workouts;
  late AchievementService service;
  var now = DateTime(2026, 11, 20, 12);

  Future<void> workout(DateTime start, {bool finish = true}) async {
    final id = await db
        .into(db.workouts)
        .insert(
          WorkoutsCompanion.insert(
            startedAt: start,
            finishedAt: Value(
              finish ? start.add(const Duration(hours: 1)) : null,
            ),
          ),
        );
    await db
        .into(db.workoutSets)
        .insert(
          WorkoutSetsCompanion.insert(
            workoutId: id,
            exerciseId: 'ex',
            exerciseOrder: 0,
            setIndex: 0,
            setType: SetType.weightReps,
            weightKg: const Value(50),
            reps: const Value(10),
            completedAt: start,
          ),
        );
  }

  setUp(() async {
    now = DateTime(2026, 11, 20, 12);
    db = AppDatabase.forTesting();
    await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: 'ex',
            name: 'Ex',
            category: 'strength',
            primaryMuscles: const ['chest'],
            secondaryMuscles: const [],
            instructions: const [],
            images: const [],
            setType: SetType.weightReps,
            isCustom: false,
          ),
        );
    settings = SettingsRepo(db);
    workouts = WorkoutRepo(db, now: () => now);
    service = AchievementService(
      settings: settings,
      workouts: workouts,
      measurements: MeasurementRepo(db),
      plan: PlanRepo(db, () => now),
      phaseTags: () async => const {},
      now: () => now,
    );
  });
  tearDown(() => db.close());

  test(
    'checkAfterWorkout returns new ids once and stores their dates',
    () async {
      await workout(DateTime(2026, 11, 20, 9));
      await settings.setAchievementsBackfilled();
      final first = await service.checkAfterWorkout();
      expect(first, ['workouts_1']);
      expect(await settings.achievementDates(), {
        'workouts_1': DateTime(2026, 11, 20),
      });
      expect(await service.checkAfterWorkout(), isEmpty);
    },
  );

  test('stored dates are ISO dates under achievement.<id>', () async {
    await settings.setAchievementDates({'workouts_1': DateTime(2026, 3, 5)});
    final row = await (db.select(
      db.settings,
    )..where((s) => s.key.equals('achievement.workouts_1'))).getSingle();
    expect(row.value, '2026-03-05');
  });

  test('never revoked: deleting history keeps stored dates', () async {
    await workout(DateTime(2026, 11, 20, 9));
    await settings.setAchievementsBackfilled();
    await service.checkAfterWorkout();
    await db.delete(db.workouts).go();
    expect(await service.checkAfterWorkout(), isEmpty);
    expect((await settings.achievementDates())['workouts_1'], isNotNull);
    final states = await service.load();
    final first = states.firstWhere((s) => s.def.id == 'workouts_1');
    expect(first.earned, isTrue);
    expect(first.progress, 1);
    expect(first.earnedOn, DateTime(2026, 11, 20));
  });

  test('stored date wins over a recomputed one', () async {
    await workout(DateTime(2026, 11, 20, 9));
    await settings.setAchievementDates({'workouts_1': DateTime(2026, 1, 1)});
    await settings.setAchievementsBackfilled();
    expect(await service.checkAfterWorkout(), isEmpty);
    expect(
      (await settings.achievementDates())['workouts_1'],
      DateTime(2026, 1, 1),
    );
  });

  test(
    'backfill stores history silently; later workouts are reported',
    () async {
      await workout(DateTime(2026, 11, 10, 9));
      await workout(DateTime(2026, 11, 12, 9));
      await service.backfillIfNeeded();
      expect(await settings.achievementsBackfilled(), isTrue);
      expect(
        (await settings.achievementDates())['workouts_1'],
        DateTime(2026, 11, 10),
      );
      expect(await service.checkAfterWorkout(), isEmpty);
    },
  );

  test(
    'before the backfill only achievements earned today are announced',
    () async {
      await workout(DateTime(2026, 11, 10, 9));
      await workout(DateTime(2026, 11, 20, 9));
      final ids = await service.checkAfterWorkout();
      // The first workout was earned in the past: stored silently. The second
      // session reached 1 t today, so only that one is announced.
      expect(ids, ['tonnes_1']);
      expect(
        (await settings.achievementDates())['workouts_1'],
        DateTime(2026, 11, 10),
      );

      await db.delete(db.workouts).go();
      await db.delete(db.settings).go();
      await workout(DateTime(2026, 11, 20, 9));
      expect(await service.checkAfterWorkout(), ['workouts_1']);
    },
  );

  test('streak achievements use the plan and trained days', () async {
    now = DateTime(2026, 11, 1, 12);
    await PlanRepo(db, () => now).setWeeklyPattern({
      for (var w = 1; w <= 7; w++) w: const PatternDay(planned: true),
    });
    for (var i = 0; i < 5; i++) {
      await workout(DateTime(2026, 11, 1 + i, 9));
    }
    now = DateTime(2026, 11, 5, 12);
    await settings.setAchievementsBackfilled();
    final ids = await service.checkAfterWorkout();
    expect(ids, containsAll(['workouts_1', 'streak_5']));
    expect(
      (await settings.achievementDates())['streak_5'],
      DateTime(2026, 11, 5),
    );
  });

  test(
    'body-weight-relative stays hidden until body weight is logged',
    () async {
      final types = await db.select(db.measurementTypes).get();
      final bw = types.firstWhere((t) => t.isBodyWeight);
      var states = await service.load();
      expect(states.firstWhere((s) => s.def.id == 'bw_bench').hidden, isTrue);
      await MeasurementRepo(db).record(bw.id, 80, DateTime(2026, 11, 1));
      states = await service.load();
      final bench = states.firstWhere((s) => s.def.id == 'bw_bench');
      expect(bench.hidden, isFalse);
      expect(bench.label, '0 %');
    },
  );

  test('concurrent checks announce an achievement only once', () async {
    await workout(DateTime(2026, 11, 20, 9));
    await settings.setAchievementsBackfilled();
    final results = await Future.wait([
      service.checkAfterWorkout(),
      service.checkAfterWorkout(),
      service.checkAfterWorkout(),
    ]);
    final all = [for (final r in results) ...r];
    expect(all.where((id) => id == 'workouts_1'), hasLength(1));
  });

  test('concurrent backfill and check do not double-announce', () async {
    await workout(DateTime(2026, 11, 20, 9));
    final results = await Future.wait([
      service.backfillIfNeeded().then((_) => <String>[]),
      service.checkAfterWorkout(),
      service.checkAfterWorkout(),
    ]);
    final all = [for (final r in results) ...r];
    expect(all.where((id) => id == 'workouts_1').length, lessThanOrEqualTo(1));
  });
}
