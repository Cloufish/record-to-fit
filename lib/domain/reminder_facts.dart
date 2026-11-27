/// Gathers the facts a reminder for a given date can talk about.
///
/// Facts for a future date assume no further workouts happen before it; any
/// workout logged means the app was opened, which rebuilds the schedule.
library;

import '../data/db.dart' show Exercise, WorkoutSet;
import '../data/plan_repo.dart';
import '../data/routine_repo.dart';
import '../data/settings_repo.dart';
import '../data/workout_repo.dart';
import 'best_set.dart';
import 'duration_format.dart';
import 'muscles.dart';
import 'plan.dart';
import 'reminder_messages.dart';
import 'set_type.dart';
import 'streak.dart';
import 'units.dart';
import 'volume.dart';

/// Whole calendar days from [a] to [b] (DST-safe).
int daysBetween(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// A neglected group needs at least this many idle days to be worth a mention.
const _neglectedMinDays = 3;

/// "Bench Press 80 kg × 8", "Pull-up 12 reps", "Pull-up +10 kg × 6",
/// "Plank 60 s"; null when [sets] has no usable working set.
String? phraseBestSet(
  String name,
  SetType type,
  List<WorkoutSet> sets,
  WeightUnit unit,
) {
  final work = sets.where((s) => !s.isWarmup).toList();
  WorkoutSet? top;
  bool better(WorkoutSet a, WorkoutSet b) => switch (type) {
    SetType.weightReps => a.weightKg! > b.weightKg!,
    SetType.assisted => a.weightKg! < b.weightKg!,
    SetType.timed => a.seconds! > b.seconds!,
    SetType.bodyweightReps =>
      (a.weightKg ?? 0) > (b.weightKg ?? 0) ||
          ((a.weightKg ?? 0) == (b.weightKg ?? 0) && a.reps! > b.reps!),
  };
  for (final s in work) {
    final usable = switch (type) {
      SetType.weightReps || SetType.assisted => s.weightKg != null,
      SetType.timed => s.seconds != null,
      SetType.bodyweightReps => s.reps != null,
    };
    if (!usable) continue;
    if (top == null || better(s, top)) top = s;
  }
  if (top == null) return null;
  return switch (type) {
    SetType.weightReps =>
      '$name ${formatWeight(top.weightKg!, unit)} × ${top.reps ?? 0}',
    SetType.assisted =>
      '$name assisted ${formatWeight(top.weightKg!, unit)} × ${top.reps ?? 0}',
    SetType.timed => '$name ${formatDuration(top.seconds!)}',
    SetType.bodyweightReps =>
      (top.weightKg ?? 0) > 0
          ? '$name +${formatWeight(top.weightKg!, unit)} × ${top.reps}'
          : '$name ${top.reps} reps',
  };
}

/// Loads everything once, then answers [factsFor] per date from memory (plus a
/// small cache of per-routine lookups).
class ReminderFactsLoader {
  ReminderFactsLoader._({
    required this.lastTrainedDate,
    required WorkoutRepo workouts,
    required RoutineRepo routines,
    required DateTime? firstPlanDate,
    required List<DayPlan> planDays,
    required Map<DateTime, int> trained,
    required List<(WorkoutSet, Exercise)> sets,
    required WeightUnit unit,
    required Map<MuscleGroup, int?> thresholds,
    required List<(Exercise, SessionBest)> prCandidates,
  }) : _workouts = workouts,
       _routines = routines,
       _firstPlanDate = firstPlanDate,
       _planDays = planDays,
       _trained = trained,
       _sets = sets,
       _unit = unit,
       _thresholds = thresholds,
       _prCandidates = prCandidates;

  /// Local date of the most recent workout with a working set, if any.
  final DateTime? lastTrainedDate;

  final WorkoutRepo _workouts;
  final RoutineRepo _routines;
  final DateTime? _firstPlanDate;
  final List<DayPlan> _planDays;
  final Map<DateTime, int> _trained;
  final List<(WorkoutSet, Exercise)> _sets;
  final WeightUnit _unit;
  final Map<MuscleGroup, int?> _thresholds;
  final List<(Exercise, SessionBest)> _prCandidates;
  final Map<int, (String?, String?)> _routineCache = {};
  late final Map<MuscleGroup, DateTime> _lastByGroup = _computeLastByGroup();
  late final List<LoggedSet> _logged = [
    for (final (s, e) in _sets)
      LoggedSet(
        _muscles(e.primaryMuscles),
        _muscles(e.secondaryMuscles),
        s.isWarmup,
        s.completedAt,
      ),
  ];

  /// [horizonEnd] is the last date facts will be asked for.
  static Future<ReminderFactsLoader> load({
    required PlanRepo plan,
    required WorkoutRepo workouts,
    required RoutineRepo routines,
    required SettingsRepo settings,
    required DateTime now,
    required DateTime horizonEnd,
  }) async {
    final today = dayOf(now);
    final first = await plan.firstEffectiveDate();
    final trained = await workouts.trainedDayCounts(DateTime(2000), today);
    final unit = await settings.weightUnit();
    final sets = await workouts.setsBetween(DateTime(2000), addDays(today, 1));
    final planDays = first == null || first.isAfter(horizonEnd)
        ? <DayPlan>[]
        : await plan.planBetween(first, horizonEnd);

    // Only an exercise trained in the last week can hold a recent PR.
    final recentCut = addDays(today, -7);
    final recent = <String, Exercise>{
      for (final (s, e) in sets)
        if (!s.isWarmup && !s.completedAt.isBefore(recentCut)) e.id: e,
    };
    final prs = <(Exercise, SessionBest)>[];
    for (final e in recent.values) {
      final history = bestPerSession(
        e.setType,
        await workouts.sessionsForExercise(e.id),
        unit: unit,
      );
      final pr = latestIfPersonalBest(
        history,
        lowerIsBetter: e.setType == SetType.assisted,
      );
      if (pr != null) prs.add((e, pr));
    }

    DateTime? last;
    for (final e in trained.entries) {
      if (e.value > 0 && (last == null || e.key.isAfter(last))) last = e.key;
    }
    return ReminderFactsLoader._(
      lastTrainedDate: last,
      workouts: workouts,
      routines: routines,
      firstPlanDate: first,
      planDays: planDays,
      trained: trained,
      sets: sets,
      unit: unit,
      thresholds: await settings.thresholds(),
      prCandidates: prs,
    );
  }

  static List<Muscle> _muscles(List<String> names) => [
    for (final n in names) ?Muscle.fromDb(n),
  ];

  Map<MuscleGroup, DateTime> _computeLastByGroup() {
    final out = <MuscleGroup, DateTime>{};
    for (final (s, e) in _sets) {
      if (s.isWarmup) continue;
      final day = dayOf(s.completedAt);
      final primary = _muscles(e.primaryMuscles);
      final secondary = _muscles(e.secondaryMuscles);
      for (final g in MuscleGroup.values) {
        if (groupCredit(g, primary, secondary) <= 0) continue;
        final seen = out[g];
        if (seen == null || day.isAfter(seen)) out[g] = day;
      }
    }
    return out;
  }

  Future<ReminderFacts> factsFor(DateTime forDate) async {
    final date = dayOf(forDate);
    final plan = _planDays.where((d) => d.date == date).firstOrNull;

    var streak = 0;
    var atRisk = false;
    final first = _firstPlanDate;
    if (first != null && !first.isAfter(date)) {
      final result = computeStreak(
        days: [
          for (final d in _planDays)
            if (!d.date.isAfter(date)) d,
        ],
        trainedCounts: _trained,
        asOf: date,
      );
      streak = result.streak;
      atRisk = result.atRisk;
    }

    String? routineName;
    String? lastBest;
    if (plan != null && plan.planned && plan.routineId != null) {
      final (name, best) = await _routineFacts(plan.routineId!);
      routineName = name;
      lastBest = best;
    }

    final (group, groupDays) = _neglected(date);
    final last = lastTrainedDate;
    return ReminderFacts(
      routineName: routineName,
      lastBestSet: lastBest,
      streak: streak,
      nextMilestone: nextMilestone(streak),
      streakAtRisk: atRisk,
      recentPr: _recentPr(date),
      neglectedGroup: group?.label,
      neglectedDays: groupDays,
      daysSinceLastWorkout: last == null ? null : daysBetween(last, date),
    );
  }

  /// Routine name and the last best set of its first exercise; both null if
  /// the routine was deleted.
  Future<(String?, String?)> _routineFacts(int routineId) async {
    final cached = _routineCache[routineId];
    if (cached != null) return cached;
    (String?, String?) result;
    try {
      final r = await _routines.get(routineId);
      String? best;
      if (r.items.isNotEmpty) {
        final ex = r.items.first.$2;
        final sets = await _workouts.lastSessionSets(ex.id);
        best = phraseBestSet(ex.name, ex.setType, sets, _unit);
      }
      result = (r.routine.name, best);
    } on StateError {
      result = (null, null);
    }
    return _routineCache[routineId] = result;
  }

  /// Tracked group with the most idle days (ties: fewest sets this week).
  (MuscleGroup?, int?) _neglected(DateTime date) {
    MuscleGroup? pick;
    var pickDays = 0;
    double? pickSets;
    Map<MuscleGroup, double>? weekly;
    for (final g in MuscleGroup.values) {
      if (_thresholds[g] == null) continue;
      final last = _lastByGroup[g];
      if (last == null) continue;
      final idle = daysBetween(last, date);
      if (idle < _neglectedMinDays) continue;
      if (pick == null || idle > pickDays) {
        pick = g;
        pickDays = idle;
        pickSets = null;
      } else if (idle == pickDays) {
        weekly ??= actualSets(
          _logged,
          now: DateTime(date.year, date.month, date.day, 23, 59),
        );
        pickSets ??= weekly[pick]!;
        if (weekly[g]! < pickSets) {
          pick = g;
          pickSets = weekly[g];
        }
      }
    }
    return pick == null ? (null, null) : (pick, pickDays);
  }

  String? _recentPr(DateTime date) {
    (Exercise, SessionBest)? pick;
    for (final c in _prCandidates) {
      final d = c.$2.date;
      if (d.isBefore(addDays(date, -7)) || !d.isBefore(addDays(date, 1))) {
        continue;
      }
      if (pick == null || d.isAfter(pick.$2.date)) pick = c;
    }
    return pick == null ? null : '${pick.$1.name} ${pick.$2.label}';
  }
}

/// Facts for one date; see [ReminderFactsLoader] for planning many at once.
Future<ReminderFacts> factsFor(
  DateTime forDate, {
  required PlanRepo plan,
  required WorkoutRepo workouts,
  required RoutineRepo routines,
  required SettingsRepo settings,
  required DateTime now,
}) async {
  final loader = await ReminderFactsLoader.load(
    plan: plan,
    workouts: workouts,
    routines: routines,
    settings: settings,
    now: now,
    horizonEnd: dayOf(forDate).isAfter(dayOf(now))
        ? dayOf(forDate)
        : dayOf(now),
  );
  return loader.factsFor(forDate);
}
