import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/heatmap.dart';

void main() {
  test('levels: busiest day darkest, the rest by quartile', () {
    final level = heatLevels([0, 4, 8, 12, 16, 20, 30]);
    expect(level(0), 0);
    expect(level(4), 1); // nothing below
    expect(level(8), 1); // 1 of 6 below
    expect(level(12), 2); // 2 of 6
    expect(level(16), 3); // 3 of 6
    expect(level(20), 3); // 4 of 6, capped below the top
    expect(level(30), 4);
    // One kind of day only: all darkest.
    expect(heatLevels([10, 10]).call(10), 4);
    expect(heatLevels(const []).call(5), 0);
  });

  test('grid: 53 Monday-first weeks ending today, future days empty', () {
    // Wed 23 Dec 2026.
    final today = DateTime(2026, 12, 23, 18, 30);
    final h = buildHeatmap(setsPerDay: const {}, today: today);
    expect(h.weeks, hasLength(53));
    expect(h.weeks.first.first!.date, DateTime(2025, 12, 22)); // a Monday
    final last = h.weeks.last;
    expect(last[2]!.date, DateTime(2026, 12, 23));
    expect(last[3], isNull);
    expect(last[6], isNull);
    expect(h.trainedDays, 0);
    expect(h.countedDays, 0);
    expect(h.averageSets, 0);
    expect(h.trainedShare, 0);
  });

  test('stats count from the first workout inside the year', () {
    final today = DateTime(2026, 12, 23);
    final h = buildHeatmap(
      setsPerDay: {
        DateTime(2026, 12, 14, 7): 10,
        DateTime(2026, 12, 16): 20,
        DateTime(2026, 12, 23): 30,
        DateTime(2025, 1, 1): 99, // outside the grid
      },
      today: today,
      firstWorkout: DateTime(2026, 12, 14, 7),
    );
    expect(h.trainedDays, 3);
    expect(h.totalSets, 60);
    expect(h.averageSets, 20);
    expect(h.countedDays, 10); // 14..23 Dec
    expect(h.trainedShare, closeTo(0.3, 1e-9));
    final cell = h.weeks.last[2]!;
    expect(cell.sets, 30);
    expect(cell.level, 4);
    expect(h.weeks.last[0]!.date, DateTime(2026, 12, 21));
    expect(h.weeks[h.weeks.length - 2][0]!.sets, 10); // Mon 14 Dec

    // A first workout before the grid counts every grid day up to today.
    final all = buildHeatmap(
      setsPerDay: const {},
      today: today,
      firstWorkout: DateTime(2020),
    );
    expect(all.countedDays, 52 * 7 + 3);
  });
}
