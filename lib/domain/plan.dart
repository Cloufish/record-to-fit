/// Pure planning logic: weekly pattern versions plus per-day overrides.
library;

/// Local midnight of [d]; every plan date is keyed this way.
DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// [d] shifted by [n] calendar days (DST-safe), at local midnight.
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

class PatternDay {
  const PatternDay({required this.planned, this.routineId});

  final bool planned;
  final int? routineId;
}

class DayOverride {
  const DayOverride({
    required this.date,
    required this.kind,
    this.routineId,
    this.freeSkip = false,
    this.moved = false,
  });

  final DateTime date;

  /// 'skip' or 'planned'.
  final String kind;
  final int? routineId;
  final bool freeSkip;
  final bool moved;
}

class DayPlan {
  const DayPlan({
    required this.date,
    required this.planned,
    this.routineId,
    this.skipped = false,
    this.neutral = false,
    this.moved = false,
  });

  final DateTime date;

  /// A planned day with a null [routineId] is shown as "Workout".
  final bool planned;
  final int? routineId;
  final bool skipped;

  /// A free skip or a moved-away source: never breaks the streak.
  final bool neutral;

  /// A skip created by moving this day elsewhere.
  final bool moved;
}

/// Plan for every local date in [from]..[to] inclusive. [versions] are
/// (effective-from, weekday -> day) pairs; overrides win over the pattern.
List<DayPlan> planBetween(
  DateTime from,
  DateTime to, {
  required List<(DateTime, Map<int, PatternDay>)> versions,
  required Map<DateTime, DayOverride> overrides,
}) {
  final sorted = [...versions]..sort((a, b) => a.$1.compareTo(b.$1));
  final out = <DayPlan>[];
  for (var d = dayOf(from); !d.isAfter(dayOf(to)); d = addDays(d, 1)) {
    final ov = overrides[d];
    if (ov != null) {
      if (ov.kind == 'skip') {
        out.add(
          DayPlan(
            date: d,
            planned: false,
            skipped: true,
            neutral: ov.freeSkip || ov.moved,
            moved: ov.moved,
          ),
        );
      } else {
        out.add(DayPlan(date: d, planned: true, routineId: ov.routineId));
      }
      continue;
    }
    Map<int, PatternDay>? pattern;
    for (final v in sorted) {
      if (!v.$1.isAfter(d)) pattern = v.$2;
    }
    final pd = pattern?[d.weekday];
    out.add(
      DayPlan(
        date: d,
        planned: pd?.planned ?? false,
        routineId: pd?.planned == true ? pd?.routineId : null,
      ),
    );
  }
  return out;
}

/// Free skips left in [date]'s calendar quarter (2 per quarter, floor 0).
/// Moves never use a skip.
int freeSkipsLeft(DateTime date, Iterable<DayOverride> overrides) {
  int quarter(DateTime d) => (d.month - 1) ~/ 3;
  final used = overrides.where(
    (o) =>
        o.kind == 'skip' &&
        o.freeSkip &&
        !o.moved &&
        o.date.year == date.year &&
        quarter(o.date) == quarter(date),
  );
  final left = 2 - used.length;
  return left < 0 ? 0 : left;
}
