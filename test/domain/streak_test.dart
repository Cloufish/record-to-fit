import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/plan.dart';
import 'package:record_to_fit/domain/streak.dart';

DateTime d(int n) => DateTime(2026, 11, n);

const _p = PatternDay(planned: true);
const _r = PatternDay(planned: false);

Map<int, PatternDay> _pattern(Set<int> weekdays) => {
  for (var w = 1; w <= 7; w++) w: weekdays.contains(w) ? _p : _r,
};

final monWedFri = _pattern({1, 3, 5});
final monTue = _pattern({1, 2});

List<DayPlan> plan(Map<int, PatternDay> p, DateTime from, DateTime to) =>
    planBetween(from, to, versions: [(d(1), p)], overrides: {});

List<DayPlan> planWith(
  Map<int, PatternDay> p, {
  required Map<DateTime, bool> skips,
  required DateTime from,
  required DateTime to,
}) => planBetween(
  from,
  to,
  versions: [(d(1), p)],
  overrides: {
    for (final e in skips.entries)
      e.key: DayOverride(date: e.key, kind: 'skip', freeSkip: e.value),
  },
);

void main() {
  test('kept same day and with one-day grace', () {
    final r = computeStreak(
      days: plan(monWedFri, d(2), d(9)),
      trainedCounts: {d(2): 1, d(5): 1, d(6): 1},
      asOf: d(8),
    );
    expect(r.streak, 3);
  });

  test('one workout keeps one planned day', () {
    final r = computeStreak(
      days: plan(monTue, d(2), d(9)),
      trainedCounts: {d(3): 1},
      asOf: d(6),
    );
    expect(r.marks[d(2)], DayMark.missed);
    expect(r.marks[d(3)], DayMark.trained);
    expect(r.streak, 1);
  });

  test('yesterday is pending, not missed, and streak at risk', () {
    final r = computeStreak(
      days: plan(monWedFri, d(2), d(7)),
      trainedCounts: {d(2): 1},
      asOf: d(5),
    );
    expect(r.marks[d(4)], DayMark.pending);
    expect(r.streak, 1);
    expect(r.atRisk, isTrue);
  });

  test('free skips neutral; skip without free counts as missed', () {
    final a = computeStreak(
      days: planWith(monWedFri, skips: {d(4): true}, from: d(2), to: d(9)),
      trainedCounts: {d(2): 1, d(6): 1},
      asOf: d(8),
    );
    expect(a.streak, 2);
    expect(a.marks[d(4)], DayMark.skippedFree);
    final b = computeStreak(
      days: planWith(monWedFri, skips: {d(4): false}, from: d(2), to: d(9)),
      trainedCounts: {d(2): 1, d(6): 1},
      asOf: d(8),
    );
    expect(b.streak, 1);
    expect(b.marks[d(4)], DayMark.skippedMissed);
  });

  test('unplanned workouts do not add to streak', () {
    expect(
      computeStreak(
        days: plan(monWedFri, d(2), d(9)),
        trainedCounts: {d(2): 1, d(3): 1},
        asOf: d(4),
      ).streak,
      1,
    );
  });

  test('future planned days and trained unplanned days are marked', () {
    final r = computeStreak(
      days: plan(monWedFri, d(2), d(9)),
      trainedCounts: {d(3): 1},
      asOf: d(4),
    );
    expect(r.marks[d(6)], DayMark.plannedFuture);
    expect(r.marks[d(3)], DayMark.trained);
    expect(r.marks[d(7)], DayMark.rest);
  });

  test('grace across a rest day', () {
    final r = computeStreak(
      days: plan(monWedFri, d(2), d(9)),
      trainedCounts: {d(3): 1, d(4): 1},
      asOf: d(5),
    );
    expect(r.marks[d(2)], DayMark.trained);
    expect(r.streak, 2);
  });

  test('moved-away source is neutral and never breaks the streak', () {
    final days = planBetween(
      d(2),
      d(9),
      versions: [(d(1), monWedFri)],
      overrides: {d(4): DayOverride(date: d(4), kind: 'skip', moved: true)},
    );
    final r = computeStreak(
      days: days,
      trainedCounts: {d(2): 1, d(6): 1},
      asOf: d(8),
    );
    expect(r.streak, 2);
    expect(r.marks[d(4)], DayMark.skippedFree);
  });

  test('two workouts on one day keep yesterday and today', () {
    final r = computeStreak(
      days: plan(monTue, d(2), d(9)),
      trainedCounts: {d(3): 2},
      asOf: d(3),
    );
    expect(r.marks[d(2)], DayMark.trained);
    expect(r.marks[d(3)], DayMark.trained);
    expect(r.streak, 2);
  });

  test('not at risk when the streak is 0', () {
    final r = computeStreak(
      days: plan(monWedFri, d(2), d(7)),
      trainedCounts: {},
      asOf: d(5),
    );
    expect(r.marks[d(4)], DayMark.pending);
    expect(r.streak, 0);
    expect(r.atRisk, isFalse);
  });

  test('longest streak survives a later miss', () {
    // Mon/Wed/Fri from Mon 2 Nov: 2, 4, 6 kept, 9 missed, 11 kept.
    final r = computeStreak(
      days: plan(monWedFri, d(2), d(12)),
      trainedCounts: {d(2): 1, d(4): 1, d(6): 1, d(11): 1},
      asOf: d(12),
    );
    expect(r.streak, 1);
    expect(r.longest, 3);
  });

  test('longest equals current while unbroken; pending days do not count', () {
    final r = computeStreak(
      days: plan(monWedFri, d(2), d(7)),
      trainedCounts: {d(2): 1},
      asOf: d(5),
    );
    expect(r.marks[d(4)], DayMark.pending);
    expect(r.longest, 1);
    expect(r.streak, 1);
  });

  test('milestones', () {
    expect([4, 5, 10, 25, 50, 100, 120, 150].map(isMilestone), [
      false,
      true,
      true,
      true,
      true,
      true,
      false,
      true,
    ]);
    expect(nextMilestone(12), 25);
    expect(nextMilestone(100), 150);
  });
}
