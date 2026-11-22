import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/plan.dart';

DateTime d(int n) => DateTime(2026, 11, n);

const _p = PatternDay(planned: true);
const _r = PatternDay(planned: false);

Map<int, PatternDay> _pattern(Set<int> weekdays) => {
  for (var w = 1; w <= 7; w++) w: weekdays.contains(w) ? _p : _r,
};

final monWedFri = _pattern({1, 3, 5});
final satOnly = _pattern({6});

DayOverride skipOv(DateTime date, {bool free = false, bool moved = false}) =>
    DayOverride(date: date, kind: 'skip', freeSkip: free, moved: moved);

DayOverride plannedOv(DateTime date, {int? routineId}) =>
    DayOverride(date: date, kind: 'planned', routineId: routineId);

void main() {
  test('overrides win over pattern; skip makes day unplanned', () {
    final days = planBetween(
      d(2),
      d(8),
      versions: [(d(1), monWedFri)],
      overrides: {
        d(4): skipOv(d(4), free: true),
        d(7): plannedOv(d(7), routineId: 3),
      },
    );
    expect(days.where((x) => x.planned).map((x) => x.date), [d(2), d(6), d(7)]);
    expect(days.firstWhere((x) => x.date == d(4)).skipped, isTrue);
    expect(days.firstWhere((x) => x.date == d(7)).routineId, 3);
  });

  test('pattern change does not rewrite history', () {
    final days = planBetween(
      d(2),
      d(8),
      versions: [(d(1), monWedFri), (d(5), satOnly)],
      overrides: {},
    );
    expect(days.where((x) => x.planned).map((x) => x.date), [d(2), d(4), d(7)]);
  });

  test('no planned days before first version', () {
    expect(
      planBetween(
        d(2),
        d(8),
        versions: [(d(6), monWedFri)],
        overrides: {},
      ).where((x) => x.planned).map((x) => x.date),
      [d(6)],
    );
  });

  test('free skips: 2 per quarter, no carry-over, moves excluded', () {
    expect(
      freeSkipsLeft(DateTime(2026, 11, 20), [
        skipOv(DateTime(2026, 10, 5), free: true),
      ]),
      1,
    );
    expect(
      freeSkipsLeft(DateTime(2026, 11, 20), [
        skipOv(DateTime(2026, 10, 5), free: true),
        skipOv(DateTime(2026, 11, 1), free: true),
      ]),
      0,
    );
    expect(
      freeSkipsLeft(DateTime(2026, 11, 20), [
        skipOv(DateTime(2026, 11, 1), free: true, moved: true),
      ]),
      2,
    );
    expect(
      freeSkipsLeft(DateTime(2027, 1, 2), [
        skipOv(DateTime(2026, 12, 5), free: true),
      ]),
      2,
    );
  });

  test('dayOf strips the time', () {
    expect(dayOf(DateTime(2026, 11, 4, 23, 59)), d(4));
  });
}
