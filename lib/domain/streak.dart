/// Pure streak derivation from the plan and the days trained.
library;

import 'plan.dart';

enum DayMark {
  trained,
  missed,
  pending,
  plannedFuture,
  rest,
  skippedFree,
  skippedMissed,
}

class StreakResult {
  const StreakResult({
    required this.streak,
    required this.atRisk,
    required this.marks,
    this.longest = 0,
  });

  final int streak;

  /// The longest run of kept planned workouts so far (at least [streak]).
  final int longest;
  final bool atRisk;
  final Map<DateTime, DayMark> marks;
}

/// [days] must be consecutive local dates; [trainedCounts] maps local dates to
/// the number of qualifying workouts that day; [asOf] is "today".
StreakResult computeStreak({
  required List<DayPlan> days,
  required Map<DateTime, int> trainedCounts,
  required DateTime asOf,
}) {
  final today = dayOf(asOf);
  final sorted = [...days]..sort((a, b) => a.date.compareTo(b.date));
  final remaining = {
    for (final e in trainedCounts.entries) dayOf(e.key): e.value,
  };
  final planned = [
    for (final d in sorted)
      if (d.planned) d,
  ];

  // Each workout keeps at most one planned day: own date first...
  final kept = <DateTime>{};
  for (final p in planned) {
    final left = remaining[p.date] ?? 0;
    if (left > 0) {
      remaining[p.date] = left - 1;
      kept.add(p.date);
    }
  }
  // ...then a leftover workout on the next date.
  for (final p in planned) {
    if (kept.contains(p.date)) continue;
    final next = addDays(p.date, 1);
    final left = remaining[next] ?? 0;
    if (left > 0) {
      remaining[next] = left - 1;
      kept.add(p.date);
    }
  }

  // Status per counted day (ascending): true kept, false missed, null pending.
  final marks = <DateTime, DayMark>{};
  final statuses = <(DateTime, bool?)>[];
  final pendingUnkept = <DateTime>[];
  for (final d in sorted) {
    if (d.planned) {
      if (d.date.isAfter(today)) {
        marks[d.date] = DayMark.plannedFuture;
      } else if (kept.contains(d.date)) {
        marks[d.date] = DayMark.trained;
        statuses.add((d.date, true));
      } else if (!today.isAfter(addDays(d.date, 1))) {
        marks[d.date] = DayMark.pending;
        statuses.add((d.date, null));
        pendingUnkept.add(d.date);
      } else {
        marks[d.date] = DayMark.missed;
        statuses.add((d.date, false));
      }
    } else if (d.skipped) {
      if (d.neutral) {
        marks[d.date] = DayMark.skippedFree;
      } else {
        marks[d.date] = DayMark.skippedMissed;
        if (!d.date.isAfter(today)) statuses.add((d.date, false));
      }
    } else {
      marks[d.date] = DayMark.rest;
    }
  }
  // Unplanned (or otherwise unmarked) days with a workout still show a tick.
  for (final e in trainedCounts.entries) {
    final k = dayOf(e.key);
    if (e.value > 0 && (marks[k] == null || marks[k] == DayMark.rest)) {
      marks[k] = DayMark.trained;
    }
  }

  var streak = 0;
  for (final s in statuses.reversed) {
    if (s.$2 == null) continue;
    if (s.$2!) {
      streak++;
    } else {
      break;
    }
  }

  var longest = 0, run = 0;
  for (final s in statuses) {
    if (s.$2 == null) continue;
    run = s.$2! ? run + 1 : 0;
    if (run > longest) longest = run;
  }

  var atRisk = false;
  if (streak > 0) {
    // A pending day whose grace ends today.
    atRisk = pendingUnkept.any((d) => addDays(d, 1) == today);
  }
  return StreakResult(
    streak: streak,
    atRisk: atRisk,
    marks: marks,
    longest: longest,
  );
}

const _baseMilestones = [5, 10, 25, 50, 100];

bool isMilestone(int streak) =>
    _baseMilestones.contains(streak) || (streak > 100 && streak % 50 == 0);

int nextMilestone(int streak) {
  for (final m in _baseMilestones) {
    if (m > streak) return m;
  }
  return (streak ~/ 50 + 1) * 50;
}
