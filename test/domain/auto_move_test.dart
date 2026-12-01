import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/auto_move.dart';
import 'package:record_to_fit/domain/plan.dart';
import 'package:record_to_fit/domain/streak.dart';

void main() {
  // Wednesday 2026-11-04.
  final today = DateTime(2026, 11, 4);
  final since = DateTime(2026, 10, 1);

  /// Plan from 2026-10-19 to 2026-12-31: [weekdays] -> routine id.
  List<DayPlan> plan(
    Map<int, int> weekdays, {
    Map<DateTime, DayOverride> overrides = const {},
  }) => planBetween(
    DateTime(2026, 10, 19),
    DateTime(2026, 12, 31),
    versions: [
      (
        DateTime(2026, 10, 1),
        {
          for (var w = 1; w <= 7; w++)
            w: PatternDay(
              planned: weekdays.containsKey(w),
              routineId: weekdays[w],
            ),
        },
      ),
    ],
    overrides: overrides,
  );

  List<AutoMove> run(
    List<DayPlan> days, {
    Map<DateTime, int> trained = const {},
    Set<DateTime> targets = const {},
    Set<int> excluded = const {},
    DateTime? now,
  }) => planAutoMoves(
    days: days,
    trainedCounts: trained,
    today: now ?? today,
    since: since,
    autoTargets: targets,
    excludedRoutines: excluded,
  );

  test('a miss moves to today when today is free', () {
    // Monday only; Monday 2 Nov missed (Tue grace over by Wed).
    expect(run(plan({1: 7})), [
      AutoMove(DateTime(2026, 11, 2), DateTime(2026, 11, 4), 7),
    ]);
  });

  test('a miss moves to the next free day when today is planned', () {
    expect(run(plan({1: 7, 3: 8}), trained: {DateTime(2026, 10, 28): 1}), [
      AutoMove(DateTime(2026, 11, 2), DateTime(2026, 11, 5), 7),
    ]);
  });

  test('a workout on the grace day means no move', () {
    expect(run(plan({1: 7}), trained: {DateTime(2026, 11, 3): 1}), isEmpty);
  });

  test('a miss whose grace day is today is not moved yet', () {
    expect(run(plan({2: 7})), isEmpty);
  });

  test('today with a workout logged is not a target', () {
    expect(run(plan({1: 7}), trained: {today: 1}), [
      AutoMove(DateTime(2026, 11, 2), DateTime(2026, 11, 5), 7),
    ]);
  });

  test('a missed auto target is not moved again', () {
    expect(run(plan({1: 7}), targets: {DateTime(2026, 11, 2)}), isEmpty);
  });

  test('an excluded routine stays missed while others move', () {
    final days = plan({1: 7, 2: 8});
    // Mon 2 Nov routine 7 (excluded) and Tue 3 Nov routine 8; grace over for
    // Tue only on Thu, so run on Thursday.
    final thu = DateTime(2026, 11, 5);
    expect(run(days, excluded: {7}, now: thu), [
      AutoMove(DateTime(2026, 11, 3), DateTime(2026, 11, 5), 8),
    ]);
  });

  test('10 days away with 3 misses: only the last 7 days, oldest first', () {
    // Mon, Tue, Wed planned. Today is Friday 13 Nov: Mon 2 to Wed 4 Nov are
    // older than 7 days; Mon 9, Tue 10 and Wed 11 count.
    final now = DateTime(2026, 11, 13);
    final moves = run(plan({1: 1, 2: 2, 3: 3}), now: now);
    expect(moves.map((m) => m.from), [
      DateTime(2026, 11, 9),
      DateTime(2026, 11, 10),
      DateTime(2026, 11, 11),
    ]);
    expect(moves.map((m) => m.to), [
      DateTime(2026, 11, 13),
      DateTime(2026, 11, 14),
      DateTime(2026, 11, 15),
    ]);
  });

  test('since excludes earlier misses', () {
    expect(
      planAutoMoves(
        days: plan({1: 7}),
        trainedCounts: const {},
        today: today,
        since: DateTime(2026, 11, 3),
        autoTargets: const {},
      ),
      isEmpty,
    );
  });

  test('the streak stays unbroken after an auto-move', () {
    final days = plan({1: 7});
    final moves = run(days);
    final after = [
      for (final d in days)
        if (d.date == moves.single.from)
          DayPlan(
            date: d.date,
            planned: false,
            skipped: true,
            neutral: true,
            moved: true,
          )
        else
          d,
    ];
    final r = computeStreak(
      days: after,
      trainedCounts: {DateTime(2026, 10, 26): 1},
      asOf: today,
    );
    expect(r.marks[DateTime(2026, 11, 2)], DayMark.skippedFree);
    expect(r.streak, 1);
  });

  test('notice copy', () {
    final one = [AutoMove(DateTime(2026, 12, 2), DateTime(2026, 12, 4), 1)];
    expect(
      autoMoveNotice(one, (_) => 'Push'),
      'Push moved to Fri 4/12 (missed Wed 2/12)',
    );
    expect(
      autoMoveNotice([...one, ...one], (_) => 'Push'),
      '2 missed workouts moved — see calendar',
    );
  });
}
