import 'plan.dart';

class HeatmapCell {
  const HeatmapCell(this.date, this.sets, this.level);

  final DateTime date;
  final int sets;

  /// 0 = no training, 1-4 = lightest to darkest.
  final int level;
}

class Heatmap {
  const Heatmap({
    required this.weeks,
    required this.today,
    required this.trainedDays,
    required this.countedDays,
    required this.totalSets,
  });

  /// Oldest first; each week runs Monday..Sunday, null for days after today.
  final List<List<HeatmapCell?>> weeks;
  final DateTime today;
  final int trainedDays;

  /// Days the share is taken over: the grid's days up to today, starting no
  /// earlier than the first workout.
  final int countedDays;
  final int totalSets;

  /// Average sets per training day.
  double get averageSets => trainedDays == 0 ? 0 : totalSets / trainedDays;

  /// Share (0-1) of [countedDays] with training.
  double get trainedShare => countedDays == 0 ? 0 : trainedDays / countedDays;
}

/// Shade levels from a day's sets: the year's busiest day value is darkest,
/// the rest split by how many training days had fewer sets (quartiles), so
/// the colours follow the owner's usual amount.
int Function(int sets) heatLevels(Iterable<int> values) {
  final nonZero = [
    for (final v in values)
      if (v > 0) v,
  ]..sort();
  if (nonZero.isEmpty) return (_) => 0;
  final max = nonZero.last;
  return (sets) {
    if (sets <= 0) return 0;
    if (sets >= max) return 4;
    var below = 0;
    while (below < nonZero.length && nonZero[below] < sets) {
      below++;
    }
    return (1 + 4 * below ~/ nonZero.length).clamp(1, 3);
  };
}

/// The last [weekCount] weeks up to [today] (Monday-first columns) with a
/// level per day, plus the stats line. [setsPerDay] keys are local dates;
/// [firstWorkout] is the date of the first workout ever, if any.
Heatmap buildHeatmap({
  required Map<DateTime, int> setsPerDay,
  required DateTime today,
  DateTime? firstWorkout,
  int weekCount = 53,
}) {
  final t = dayOf(today);
  final monday = addDays(t, 1 - t.weekday);
  final start = addDays(monday, -7 * (weekCount - 1));
  final byDay = {for (final e in setsPerDay.entries) dayOf(e.key): e.value};
  final inRange = <int>[];
  final weeks = <List<HeatmapCell?>>[];
  for (var w = 0; w < weekCount; w++) {
    final week = <HeatmapCell?>[];
    for (var d = 0; d < 7; d++) {
      final date = addDays(start, w * 7 + d);
      if (date.isAfter(t)) {
        week.add(null);
        continue;
      }
      final sets = byDay[date] ?? 0;
      inRange.add(sets);
      week.add(HeatmapCell(date, sets, 0));
    }
    weeks.add(week);
  }
  final level = heatLevels(inRange);
  final shaded = [
    for (final week in weeks)
      [
        for (final c in week)
          c == null ? null : HeatmapCell(c.date, c.sets, level(c.sets)),
      ],
  ];
  final first = firstWorkout == null ? null : dayOf(firstWorkout);
  final countFrom = first != null && first.isAfter(start) ? first : start;
  final counted = first == null || first.isAfter(t)
      ? 0
      : t.difference(countFrom).inDays + 1;
  return Heatmap(
    weeks: shaded,
    today: t,
    trainedDays: inRange.where((s) => s > 0).length,
    countedDays: counted,
    totalSets: inRange.fold(0, (a, b) => a + b),
  );
}
