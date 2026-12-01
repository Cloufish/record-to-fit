/// Pure planning of missed-workout auto-moves.
library;

import 'plan.dart';
import 'streak.dart';

/// One planned day moved from [from] (missed) to [to].
class AutoMove {
  const AutoMove(this.from, this.to, this.routineId);

  final DateTime from;
  final DateTime to;
  final int routineId;

  @override
  bool operator ==(Object other) =>
      other is AutoMove &&
      other.from == from &&
      other.to == to &&
      other.routineId == routineId;

  @override
  int get hashCode => Object.hash(from, to, routineId);

  @override
  String toString() => 'AutoMove($from -> $to, routine $routineId)';
}

/// Misses in `[max(since, today-7), today)`, oldest first, each moved to the
/// first free day from [today] on; routines in [excludedRoutines] never move.
/// [days] must be consecutive and reach far enough past [today] to find free
/// days; [trainedCounts] maps local dates to qualifying workouts. Marks are
/// recomputed after every move.
List<AutoMove> planAutoMoves({
  required List<DayPlan> days,
  required Map<DateTime, int> trainedCounts,
  required DateTime today,
  required DateTime since,
  required Set<DateTime> autoTargets,
  Set<int> excludedRoutines = const {},
}) {
  final t = dayOf(today);
  final windowStart = _later(dayOf(since), addDays(t, -7));
  final current = {for (final d in days) dayOf(d.date): d};
  final lastDay = days.isEmpty
      ? t
      : days.map((d) => d.date).reduce((a, b) => a.isAfter(b) ? a : b);
  final targets = {for (final d in autoTargets) dayOf(d)};
  final counts = {for (final e in trainedCounts.entries) dayOf(e.key): e.value};

  Map<DateTime, DayMark> marks() => computeStreak(
    days: current.values.toList(),
    trainedCounts: counts,
    asOf: t,
  ).marks;

  final moves = <AutoMove>[];
  for (var d = windowStart; d.isBefore(t); d = addDays(d, 1)) {
    final day = current[d];
    if (day == null || !day.planned || day.routineId == null) continue;
    if (excludedRoutines.contains(day.routineId)) continue;
    if (targets.contains(d) || marks()[d] != DayMark.missed) continue;
    DateTime? to;
    for (var c = t; !c.isAfter(lastDay); c = addDays(c, 1)) {
      final p = current[c];
      if (p == null || p.planned || p.skipped) continue;
      if ((counts[c] ?? 0) > 0) continue;
      to = c;
      break;
    }
    if (to == null) continue;
    current[d] = DayPlan(
      date: d,
      planned: false,
      skipped: true,
      neutral: true,
      moved: true,
    );
    current[to] = DayPlan(date: to, planned: true, routineId: day.routineId);
    targets.add(to);
    moves.add(AutoMove(d, to, day.routineId!));
  }
  return moves;
}

DateTime _later(DateTime a, DateTime b) => a.isAfter(b) ? a : b;

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String _short(DateTime d) => '${_weekdays[d.weekday - 1]} ${d.day}/${d.month}';

/// SnackBar copy for [moves]; [nameOf] resolves a routine id.
String autoMoveNotice(List<AutoMove> moves, String Function(int id) nameOf) {
  if (moves.length == 1) {
    final m = moves.single;
    return '${nameOf(m.routineId)} moved to ${_short(m.to)} '
        '(missed ${_short(m.from)})';
  }
  return '${moves.length} missed workouts moved — see calendar';
}
