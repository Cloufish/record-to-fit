import 'package:drift/drift.dart';

import '../domain/plan.dart' as plan;
import '../domain/plan.dart' show DayOverride, DayPlan, PatternDay, dayOf;
import '../domain/streak.dart';
import 'db.dart';
import 'workout_repo.dart';

/// Weekly plan, per-day overrides and skips. Every plan mutation goes through
/// this class so a single hook can react to plan changes.
class PlanRepo {
  PlanRepo(this._db, this._now);

  final AppDatabase _db;
  final DateTime Function() _now;

  DateTime get _today => dayOf(_now());

  Future<List<(DateTime, Map<int, PatternDay>)>> _versions() async {
    final versions = await (_db.select(
      _db.planVersions,
    )..orderBy([(v) => OrderingTerm.asc(v.effectiveFrom)])).get();
    final days = await _db.select(_db.planVersionDays).get();
    return [
      for (final v in versions)
        (
          dayOf(v.effectiveFrom),
          {
            for (final d in days.where((d) => d.versionId == v.id))
              d.weekday: PatternDay(planned: d.planned, routineId: d.routineId),
          },
        ),
    ];
  }

  Future<DateTime?> firstEffectiveDate() async {
    final v = await _versions();
    return v.isEmpty ? null : v.first.$1;
  }

  /// The pattern in effect today (all rest when none was ever set).
  Future<Map<int, PatternDay>> currentPattern() async {
    Map<int, PatternDay>? current;
    for (final v in await _versions()) {
      if (!v.$1.isAfter(_today)) current = v.$2;
    }
    return {
      for (var w = DateTime.monday; w <= DateTime.sunday; w++)
        w: current?[w] ?? const PatternDay(planned: false),
    };
  }

  /// Stores [pattern] as a new version effective today; one already effective
  /// today is replaced.
  Future<void> setWeeklyPattern(Map<int, PatternDay> pattern) =>
      _db.transaction(() async {
        final today = _today;
        await (_db.delete(
          _db.planVersions,
        )..where((v) => v.effectiveFrom.equalsValue(today))).go();
        final id = await _db
            .into(_db.planVersions)
            .insert(PlanVersionsCompanion.insert(effectiveFrom: today));
        for (var w = DateTime.monday; w <= DateTime.sunday; w++) {
          final d = pattern[w] ?? const PatternDay(planned: false);
          await _db
              .into(_db.planVersionDays)
              .insert(
                PlanVersionDaysCompanion.insert(
                  versionId: id,
                  weekday: w,
                  planned: d.planned,
                  routineId: Value(d.planned ? d.routineId : null),
                ),
              );
        }
      });

  Future<List<DayOverride>> _overrides() async => [
    for (final o in await _db.select(_db.dayOverrides).get())
      DayOverride(
        date: dayOf(o.date),
        kind: o.kind,
        routineId: o.routineId,
        freeSkip: o.freeSkip,
        moved: o.moved,
      ),
  ];

  Future<List<DayPlan>> planBetween(DateTime from, DateTime to) async {
    final overrides = {for (final o in await _overrides()) o.date: o};
    return plan.planBetween(
      from,
      to,
      versions: await _versions(),
      overrides: overrides,
    );
  }

  Future<int> freeSkipsLeft(DateTime date) async =>
      plan.freeSkipsLeft(dayOf(date), await _overrides());

  /// Settings key marking a day as the target of an auto-move.
  static const autoTargetPrefix = 'automove.target.';

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static String _targetKey(DateTime d) => '$autoTargetPrefix${_iso(dayOf(d))}';

  /// Days that received a missed workout from an auto-move.
  Future<Set<DateTime>> autoTargets() async => {
    for (final r in await _db.select(_db.settings).get())
      if (r.key.startsWith(autoTargetPrefix))
        if (DateTime.tryParse(r.key.substring(autoTargetPrefix.length))
            case final d?)
          dayOf(d),
  };

  Future<bool> _hasTarget(DateTime d) async =>
      await (_db.select(
        _db.settings,
      )..where((s) => s.key.equals(_targetKey(d)))).getSingleOrNull() !=
      null;

  Future<void> _setTarget(DateTime d, bool on) async {
    final key = _targetKey(d);
    if (on) {
      await _db
          .into(_db.settings)
          .insertOnConflictUpdate(
            SettingsCompanion.insert(key: key, value: 'true'),
          );
    } else {
      await (_db.delete(_db.settings)..where((s) => s.key.equals(key))).go();
    }
  }

  Future<void> _put(DayOverridesCompanion c) =>
      _db.into(_db.dayOverrides).insertOnConflictUpdate(c);

  /// Skips [date]. Returns whether it used a free skip.
  Future<bool> skip(DateTime date) => _db.transaction(() async {
    final day = dayOf(date);
    if (day.isBefore(_today)) {
      throw ArgumentError('Only today or a future day can be skipped');
    }
    if (!(await planBetween(day, day)).single.planned) {
      throw ArgumentError('Only a planned day can be skipped');
    }
    final others = (await _overrides()).where((o) => o.date != day);
    final free = plan.freeSkipsLeft(day, others) > 0;
    await _put(
      DayOverridesCompanion(
        date: Value(day),
        kind: const Value('skip'),
        routineId: const Value(null),
        freeSkip: Value(free),
        moved: const Value(false),
      ),
    );
    return free;
  });

  /// Moves the planned day [from] to [to] without using a skip.
  Future<void> moveDay(DateTime from, DateTime to) => _db.transaction(() async {
    final src = dayOf(from);
    final dst = dayOf(to);
    final today = _today;
    if (src.isBefore(today)) {
      throw ArgumentError('Only today or a future day can be moved');
    }
    if (dst.isBefore(today)) {
      throw ArgumentError('Cannot move a day into the past');
    }
    final lo = src.isBefore(dst) ? src : dst;
    final hi = src.isBefore(dst) ? dst : src;
    final plans = await planBetween(lo, hi);
    final srcPlan = plans.firstWhere((p) => p.date == src);
    final dstPlan = plans.firstWhere((p) => p.date == dst);
    if (!srcPlan.planned) {
      throw ArgumentError('The day being moved is not planned');
    }
    if (dstPlan.planned) {
      throw ArgumentError('The target day is already planned');
    }
    // An auto-moved day stays "moved once" wherever it is moved to.
    final carry = await _hasTarget(src);
    await _writeMove(src, dst, srcPlan.routineId);
    if (carry) {
      await _setTarget(src, false);
      await _setTarget(dst, true);
    }
  });

  Future<void> _writeMove(DateTime src, DateTime dst, int? routineId) async {
    await _put(
      DayOverridesCompanion(
        date: Value(src),
        kind: const Value('skip'),
        routineId: const Value(null),
        freeSkip: const Value(false),
        moved: const Value(true),
      ),
    );
    await _put(
      DayOverridesCompanion(
        date: Value(dst),
        kind: const Value('planned'),
        routineId: Value(routineId),
        freeSkip: const Value(false),
        moved: const Value(false),
      ),
    );
  }

  /// Like [moveDay] but [from] may be a past (missed) day. Marks [to] as an
  /// auto-move target so it is never auto-moved again.
  Future<void> autoMove(DateTime from, DateTime to) =>
      _db.transaction(() async {
        final src = dayOf(from);
        final dst = dayOf(to);
        if (dst.isBefore(_today)) {
          throw ArgumentError('Cannot move a day into the past');
        }
        final lo = src.isBefore(dst) ? src : dst;
        final hi = src.isBefore(dst) ? dst : src;
        final plans = await planBetween(lo, hi);
        final srcPlan = plans.firstWhere((p) => p.date == src);
        final dstPlan = plans.firstWhere((p) => p.date == dst);
        if (!srcPlan.planned) {
          throw ArgumentError('The day being moved is not planned');
        }
        if (dstPlan.planned || dstPlan.skipped) {
          throw ArgumentError('The target day is not free');
        }
        await _writeMove(src, dst, srcPlan.routineId);
        await _setTarget(dst, true);
      });

  Future<void> planOn(DateTime date, int routineId) => _put(
    DayOverridesCompanion(
      date: Value(dayOf(date)),
      kind: const Value('planned'),
      routineId: Value(routineId),
      freeSkip: const Value(false),
      moved: const Value(false),
    ),
  );

  Future<void> clearOverride(DateTime date) => _db.transaction(() async {
    await (_db.delete(
      _db.dayOverrides,
    )..where((o) => o.date.equalsValue(dayOf(date)))).go();
    await _setTarget(date, false);
  });

  /// Emits whenever the pattern or an override changes.
  Stream<void> watchChanges() => _db
      .tableUpdates(
        TableUpdateQuery.onAllTables([
          _db.planVersions,
          _db.planVersionDays,
          _db.dayOverrides,
        ]),
      )
      .map((_) {});
}

/// Streak as of [today]; [excludeWorkoutId] leaves one workout out (used to
/// tell whether finishing it raised the streak).
Future<StreakResult> loadStreak(
  PlanRepo planRepo,
  WorkoutRepo workouts,
  DateTime today, {
  int? excludeWorkoutId,
}) async {
  final t = dayOf(today);
  final first = await planRepo.firstEffectiveDate();
  if (first == null || first.isAfter(t)) {
    return const StreakResult(streak: 0, atRisk: false, marks: {});
  }
  final days = await planRepo.planBetween(first, t);
  final trained = await workouts.trainedDayCounts(
    first,
    t,
    excludeWorkoutId: excludeWorkoutId,
  );
  return computeStreak(days: days, trainedCounts: trained, asOf: t);
}

/// One calendar month: its plan and the mark for every day.
class MonthData {
  const MonthData({
    required this.days,
    required this.marks,
    this.routineByDay = const {},
  });

  final List<DayPlan> days;
  final Map<DateTime, DayMark> marks;

  /// Routine of the first trained workout per day (null: no routine).
  final Map<DateTime, int?> routineByDay;
}

/// Plan and marks for the month starting at [month] (first of the month).
Future<MonthData> loadMonth(
  PlanRepo planRepo,
  WorkoutRepo workouts,
  DateTime month,
  DateTime today,
) async {
  final start = DateTime(month.year, month.month);
  final end = DateTime(month.year, month.month + 1, 0);
  final t = dayOf(today);
  // Earlier days feed the grace-day matching, so start at the first version.
  final first = await planRepo.firstEffectiveDate();
  final from = first != null && first.isBefore(start) ? first : start;
  final to = end.isAfter(t) ? end : t;
  final days = await planRepo.planBetween(from, to);
  final trained = await workouts.trainedDayCounts(from, to);
  final result = computeStreak(days: days, trainedCounts: trained, asOf: t);
  final routineByDay = await workouts.trainedDayRoutineIds(start, end);
  return MonthData(
    routineByDay: routineByDay,
    days: [
      for (final d in days)
        if (!d.date.isBefore(start) && !d.date.isAfter(end)) d,
    ],
    marks: {
      for (final e in result.marks.entries)
        if (!e.key.isBefore(start) && !e.key.isAfter(end)) e.key: e.value,
    },
  );
}
