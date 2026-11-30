/// Achievements: the catalogue and a pure evaluation of the training history.
///
/// Every achievement is computed from stored workouts and measurements; only
/// the date on which one was earned is persisted (see `AchievementService`).
/// The earned date is the local date of the session that crossed the
/// threshold.
library;

import '../data/db.dart' show Exercise, Workout, WorkoutSet;
import 'best_set.dart';
import 'bodyweight_load.dart';
import 'exercise_metrics.dart';
import 'muscle_volume.dart' show mondayOf;
import 'muscles.dart';
import 'plan.dart';
import 'routine_phase.dart';
import 'set_type.dart';

enum AchievementGroup {
  consistency('Consistency'),
  personalBests('Personal bests'),
  lifetime('Lifetime totals'),
  variety('Variety');

  const AchievementGroup(this.label);
  final String label;
}

/// Families with three levels use bronze, silver and gold. Families with four
/// start with an untiered first milestone, then bronze, silver and gold.
enum Tier { bronze, silver, gold }

class AchievementDef {
  const AchievementDef({
    required this.id,
    required this.title,
    required this.description,
    required this.group,
    required this.threshold,
    this.tier,
    this.unit = '',
    this.bodyWeightRelative = false,
  });

  /// Stable key; persisted as the settings key `achievement.<id>`.
  final String id;
  final String title;
  final String description;
  final AchievementGroup group;
  final Tier? tier;

  /// Amount to reach, in the unit the family measures (tonnes, hours, a
  /// body-weight ratio, a count).
  final double threshold;

  /// Suffix for progress labels ("t", "h"); empty for counts.
  final String unit;

  /// Needs a logged body weight; hidden until there is one.
  final bool bodyWeightRelative;
}

List<AchievementDef> _family({
  required String idPrefix,
  required List<int> thresholds,
  required AchievementGroup group,
  required String Function(int n) title,
  required String Function(int n) description,
  String unit = '',
}) {
  const tiers = [Tier.bronze, Tier.silver, Tier.gold];
  // Four levels: the first is untiered, the rest bronze..gold.
  final offset = thresholds.length - tiers.length;
  return [
    for (var i = 0; i < thresholds.length; i++)
      AchievementDef(
        id: '$idPrefix${thresholds[i]}',
        title: title(thresholds[i]),
        description: description(thresholds[i]),
        group: group,
        threshold: thresholds[i].toDouble(),
        tier: i < offset ? null : tiers[i - offset],
        unit: unit,
      ),
  ];
}

/// Major muscle groups for the whole-body week (hips and neck excluded, as
/// are forearms, which most training only hits indirectly).
const majorMuscleGroups = {
  MuscleGroup.chest,
  MuscleGroup.back,
  MuscleGroup.shoulders,
  MuscleGroup.biceps,
  MuscleGroup.triceps,
  MuscleGroup.core,
  MuscleGroup.quads,
  MuscleGroup.hamstrings,
  MuscleGroup.glutes,
  MuscleGroup.calves,
};

/// Exercise ids that count toward the body-weight-relative lifts.
const benchIds = {'Barbell_Bench_Press_-_Medium_Grip'};
const squatIds = {'Barbell_Full_Squat', 'Barbell_Squat'};
const deadliftIds = {'Barbell_Deadlift'};

const idWholeBodyWeek = 'whole_body_week';
const idWarmupCooldown = 'warmup_cooldown';
const idBench = 'bw_bench';
const idSquat = 'bw_squat';
const idDeadlift = 'bw_deadlift';

final List<AchievementDef> achievementCatalogue = List.unmodifiable([
  ..._family(
    idPrefix: 'workouts_',
    thresholds: [1, 25, 100, 250],
    group: AchievementGroup.consistency,
    title: (n) => n == 1 ? 'First workout' : '$n workouts',
    description: (n) =>
        n == 1 ? 'Finish your first workout' : 'Finish $n workouts',
  ),
  ..._family(
    idPrefix: 'streak_',
    thresholds: [5, 10, 25, 50],
    group: AchievementGroup.consistency,
    title: (n) => 'Streak of $n',
    description: (n) => 'Reach a streak of $n planned days',
  ),
  ..._family(
    idPrefix: 'weeks_',
    thresholds: [4, 12, 26],
    group: AchievementGroup.consistency,
    title: (n) => '$n weeks in a row',
    description: (n) => 'Train in $n calendar weeks in a row',
  ),
  ..._family(
    idPrefix: 'prs_',
    thresholds: [1, 10, 50, 100],
    group: AchievementGroup.personalBests,
    title: (n) => n == 1 ? 'First PR' : '$n PRs',
    description: (n) => n == 1
        ? 'Beat your best set on an exercise'
        : 'Set $n personal records',
  ),
  const AchievementDef(
    id: idBench,
    title: 'Bench your body weight',
    description: 'Estimated 1RM on bench press of 1.0x your body weight',
    group: AchievementGroup.personalBests,
    threshold: 1.0,
    bodyWeightRelative: true,
  ),
  const AchievementDef(
    id: idSquat,
    title: 'Squat 1.5x body weight',
    description: 'Estimated 1RM on squat of 1.5x your body weight',
    group: AchievementGroup.personalBests,
    threshold: 1.5,
    bodyWeightRelative: true,
  ),
  const AchievementDef(
    id: idDeadlift,
    title: 'Deadlift 2x body weight',
    description: 'Estimated 1RM on deadlift of 2.0x your body weight',
    group: AchievementGroup.personalBests,
    threshold: 2.0,
    bodyWeightRelative: true,
  ),
  ..._family(
    idPrefix: 'tonnes_',
    thresholds: [1, 10, 100, 500],
    group: AchievementGroup.lifetime,
    unit: 't',
    title: (n) => n == 1 ? '1 tonne moved' : '$n tonnes moved',
    description: (n) => 'Lift $n t in total (weight x reps)',
  ),
  ..._family(
    idPrefix: 'cardio_',
    thresholds: [1, 10, 50],
    group: AchievementGroup.lifetime,
    unit: 'h',
    title: (n) => n == 1 ? '1 hour of cardio' : '$n hours of cardio',
    description: (n) => 'Log $n h of cardio',
  ),
  ..._family(
    idPrefix: 'stretching_',
    thresholds: [1, 5, 20],
    group: AchievementGroup.lifetime,
    unit: 'h',
    title: (n) => n == 1 ? '1 hour of stretching' : '$n hours of stretching',
    description: (n) => 'Log $n h of stretching',
  ),
  ..._family(
    idPrefix: 'exercises_',
    thresholds: [10, 25, 50],
    group: AchievementGroup.variety,
    title: (n) => '$n exercises',
    description: (n) => 'Log $n different exercises',
  ),
  const AchievementDef(
    id: idWholeBodyWeek,
    title: 'Whole-body week',
    description: 'Train all 10 major muscle groups in one calendar week',
    group: AchievementGroup.variety,
    threshold: 10,
  ),
  const AchievementDef(
    id: idWarmupCooldown,
    title: 'Warm up and cool down',
    description: 'Use a warm-up and a cool-down exercise in one workout',
    group: AchievementGroup.variety,
    threshold: 2,
  ),
]);

/// The achievements a workout may have unlocked, in catalogue order.
AchievementDef? achievementById(String id) {
  for (final d in achievementCatalogue) {
    if (d.id == id) return d;
  }
  return null;
}

/// Everything [evaluate] needs. Unfinished workouts and sets of workouts not
/// listed in [workouts] are ignored.
class AchievementHistory {
  const AchievementHistory({
    required this.workouts,
    required this.sets,
    this.bodyWeights = const [],
    this.shares = const {},
    this.streakSeries = const [],
    this.phaseTags = const {},
  });

  final List<Workout> workouts;
  final List<(WorkoutSet, Exercise)> sets;

  /// Body weight readings in kg, ascending by date.
  final List<(DateTime, double)> bodyWeights;

  /// Owner-set body weight shares by exercise id (0-1).
  final Map<String, double> shares;

  /// The streak after each trained day, ascending (see [streakSeries]).
  final List<(DateTime, int)> streakSeries;

  /// Bundled warm-up / cool-down tags (exercise id to phases).
  final Map<String, Set<RoutinePhase>> phaseTags;
}

class AchievementResult {
  const AchievementResult({
    required this.progress,
    required this.label,
    this.earnedOn,
    this.hidden = false,
  });

  /// 0..1; 1 once the threshold is reached.
  final double progress;

  /// Progress text, for example "7/10" or "64 %".
  final String label;

  /// Local date of the session that crossed the threshold.
  final DateTime? earnedOn;

  /// A body-weight-relative achievement while no body weight is logged.
  final bool hidden;

  bool get earned => earnedOn != null;
}

/// Load moved by one working set, in kg: the same volume the rest of the app
/// shows (body weight counted when logged; cardio and stretching give 0).
double _loadKg(
  (WorkoutSet, Exercise) e,
  AchievementHistory h,
  List<(DateTime, double)> bodyWeights,
) => setLoadKg(
  e.$1,
  name: e.$2.name,
  category: e.$2.category,
  share: h.shares[e.$2.id],
  history: bodyWeights,
);

const _secondsPerUntimedStretchSet = 30;

class _Session {
  _Session(this.workout, this.sets);
  final Workout workout;
  final List<(WorkoutSet, Exercise)> sets;
  DateTime get day => dayOf(workout.startedAt);
  Iterable<(WorkoutSet, Exercise)> get working =>
      sets.where((e) => !e.$1.isWarmup);
  bool get trained => sets.any((e) => !e.$1.isWarmup);
}

/// Running values per session: (session day, value so far).
typedef _Series = List<(DateTime, double)>;

double _max(_Series s) => s.fold<double>(0, (m, e) => e.$2 > m ? e.$2 : m);

DateTime? _firstReaching(_Series s, double t) {
  for (final (d, v) in s) {
    if (v >= t) return d;
  }
  return null;
}

_Series _cumulative(List<_Session> sessions, double Function(_Session) f) {
  var total = 0.0;
  final out = <(DateTime, double)>[];
  for (final s in sessions) {
    total += f(s);
    out.add((s.day, total));
  }
  return out;
}

String _num(double v) {
  var s = v.toStringAsFixed(1);
  if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
  return s;
}

AchievementResult _result(AchievementDef def, _Series series) {
  final value = _max(series);
  final t = def.threshold;
  final shown = value > t ? t : value;
  final sep = def.unit.isEmpty ? '' : ' ${def.unit}';
  return AchievementResult(
    progress: (value / t).clamp(0.0, 1.0),
    label: '${_num(shown)}/${_num(t)}$sep',
    earnedOn: _firstReaching(series, t),
  );
}

/// The streak as of each trained day (ascending): what `computeStreak` would
/// report with "today" on that day, found in one pass.
///
/// Which planned days a workout keeps does not depend on the day asked
/// about, so it is worked out once. Only the last two days can still change
/// state: an unkept planned day is pending until the day after it, then
/// missed. Older days are settled and folded into a running count.
List<(DateTime, int)> streakSeries({
  required List<DayPlan> days,
  required Map<DateTime, int> trainedCounts,
}) {
  final counts = {for (final e in trainedCounts.entries) dayOf(e.key): e.value};
  final sorted = [...days]..sort((a, b) => a.date.compareTo(b.date));
  final planned = [
    for (final p in sorted)
      if (p.planned) p,
  ];
  final remaining = {...counts};
  final kept = <DateTime>{};
  for (final p in planned) {
    final left = remaining[p.date] ?? 0;
    if (left > 0) {
      remaining[p.date] = left - 1;
      kept.add(p.date);
    }
  }
  for (final p in planned) {
    if (kept.contains(p.date)) continue;
    final next = addDays(p.date, 1);
    final left = remaining[next] ?? 0;
    if (left > 0) {
      remaining[next] = left - 1;
      kept.add(p.date);
    }
  }
  bool missedSkip(DayPlan p) => !p.planned && p.skipped && !p.neutral;

  final trained = [
    for (final e in counts.entries)
      if (e.value > 0) e.key,
  ]..sort();
  final out = <(DateTime, int)>[];
  var i = 0;
  var run = 0;
  for (final d in trained) {
    final settled = addDays(d, -2);
    while (i < sorted.length && !sorted[i].date.isAfter(settled)) {
      final p = sorted[i++];
      if (p.planned) {
        run = kept.contains(p.date) ? run + 1 : 0;
      } else if (missedSkip(p)) {
        run = 0;
      }
    }
    var streak = run;
    for (var j = i; j < sorted.length && !sorted[j].date.isAfter(d); j++) {
      final p = sorted[j];
      if (p.planned) {
        if (kept.contains(p.date)) streak++;
        // An unkept planned day this close is still pending: no effect.
      } else if (missedSkip(p)) {
        streak = 0;
      }
    }
    out.add((d, streak));
  }
  return out;
}

/// Progress and earned date of every catalogue entry (keyed by id), from
/// [h] alone.
Map<String, AchievementResult> evaluate(AchievementHistory h) {
  final finished = {
    for (final w in h.workouts)
      if (w.finishedAt != null) w.id: w,
  };
  final byWorkout = <int, List<(WorkoutSet, Exercise)>>{};
  for (final e in h.sets) {
    if (finished.containsKey(e.$1.workoutId)) {
      (byWorkout[e.$1.workoutId] ??= []).add(e);
    }
  }
  final sessions =
      [for (final w in finished.values) _Session(w, byWorkout[w.id] ?? [])]
        ..sort((a, b) {
          final c = a.workout.startedAt.compareTo(b.workout.startedAt);
          return c != 0 ? c : a.workout.id.compareTo(b.workout.id);
        });
  final trained = [
    for (final s in sessions)
      if (s.trained) s,
  ];

  final series = <String, _Series>{};
  final bodyWeightsAsc = [...h.bodyWeights]
    ..sort((a, b) => a.$1.compareTo(b.$1));

  // Consistency.
  series['workouts_'] = _cumulative(trained, (_) => 1);
  series['streak_'] = [for (final (d, n) in h.streakSeries) (d, n.toDouble())];
  series['weeks_'] = _weekRuns(trained);

  // Personal bests.
  series['prs_'] = _prSeries(sessions);

  // Lifetime totals.
  series['tonnes_'] = _cumulative(
    sessions,
    (s) =>
        s.working.fold<double>(
          0,
          (sum, e) => sum + _loadKg(e, h, bodyWeightsAsc),
        ) /
        1000,
  );
  bool cooldown(Exercise e) =>
      phasesFor(e.id, h.phaseTags).contains(RoutinePhase.cooldown);
  series['cardio_'] = _cumulative(
    sessions,
    (s) =>
        s.sets.fold<double>(
          0,
          (sum, e) =>
              sum +
              (e.$2.category == 'cardio' && e.$1.setType == SetType.timed
                  ? (e.$1.seconds ?? 0)
                  : 0),
        ) /
        3600,
  );
  series['stretching_'] = _cumulative(
    sessions,
    (s) =>
        s.sets.fold<double>(0, (sum, e) {
          if (e.$2.category != 'stretching' && !cooldown(e.$2)) return sum;
          return sum +
              (e.$1.setType == SetType.timed
                  ? (e.$1.seconds ?? 0)
                  : _secondsPerUntimedStretchSet);
        }) /
        3600,
  );

  // Variety.
  final seen = <String>{};
  series['exercises_'] = [
    for (final s in trained)
      () {
        for (final e in s.working) {
          seen.add(e.$2.id);
        }
        return (s.day, seen.length.toDouble());
      }(),
  ];
  series[idWholeBodyWeek] = _wholeBodyWeek(trained);
  series[idWarmupCooldown] = [
    for (final s in sessions)
      (
        s.day,
        () {
          final phases = <RoutinePhase>{
            for (final e in s.sets) ...phasesFor(e.$2.id, h.phaseTags),
          };
          return phases.length.toDouble();
        }(),
      ),
  ];

  final out = <String, AchievementResult>{};
  for (final def in achievementCatalogue) {
    if (def.bodyWeightRelative) {
      out[def.id] = _bodyWeightRelative(def, sessions, h.bodyWeights);
      continue;
    }
    final key = series.containsKey(def.id)
        ? def.id
        : series.keys.firstWhere((k) => def.id.startsWith(k));
    final s = series[key]!;
    out[def.id] = _result(def, s);
  }
  return out;
}

/// Run length of consecutive calendar weeks (Monday start) with a trained
/// session, dated by the first session of each week.
_Series _weekRuns(List<_Session> trained) {
  final out = <(DateTime, double)>[];
  DateTime? lastWeek;
  var run = 0;
  for (final s in trained) {
    final week = mondayOf(s.day);
    if (lastWeek != null && week == lastWeek) continue;
    run = lastWeek != null && addDays(lastWeek, 7) == week ? run + 1 : 1;
    lastWeek = week;
    out.add((s.day, run.toDouble()));
  }
  return out;
}

/// Personal records over all exercises, one entry per record (ascending).
_Series _prSeries(List<_Session> sessions) {
  final perExercise = <String, List<SessionSets>>{};
  final types = <String, SetType>{};
  for (final s in sessions) {
    final byEx = <String, List<WorkoutSet>>{};
    for (final e in s.sets) {
      (byEx[e.$2.id] ??= []).add(e.$1);
      types.putIfAbsent(e.$2.id, () => e.$1.setType);
    }
    byEx.forEach((id, sets) {
      (perExercise[id] ??= []).add((s.workout.startedAt, sets));
    });
  }
  final dates = <DateTime>[];
  perExercise.forEach((id, history) {
    final type = types[id]!;
    final points = bestPerSession(type, history);
    for (final p in personalRecords(
      points,
      lowerIsBetter: type == SetType.assisted,
    )) {
      dates.add(dayOf(p.date));
    }
  });
  dates.sort();
  return [for (var i = 0; i < dates.length; i++) (dates[i], i + 1.0)];
}

/// Most major muscle groups hit in one calendar week, so far.
_Series _wholeBodyWeek(List<_Session> trained) {
  final weeks = <DateTime, Set<MuscleGroup>>{};
  var best = 0;
  final out = <(DateTime, double)>[];
  for (final s in trained) {
    final groups = weeks.putIfAbsent(mondayOf(s.day), () => {});
    for (final e in s.working) {
      for (final n in e.$2.primaryMuscles) {
        final m = Muscle.fromDb(n);
        if (m != null && majorMuscleGroups.contains(groupOf(m))) {
          groups.add(groupOf(m));
        }
      }
    }
    if (groups.length > best) best = groups.length;
    out.add((s.day, best.toDouble()));
  }
  return out;
}

Set<String> _liftIds(String id) => switch (id) {
  idBench => benchIds,
  idSquat => squatIds,
  _ => deadliftIds,
};

/// Best e1RM of the lift against body weight. A session counts against the
/// latest body weight logged on or before it (the first reading when none
/// came earlier); the progress shown uses the latest body weight overall.
AchievementResult _bodyWeightRelative(
  AchievementDef def,
  List<_Session> sessions,
  List<(DateTime, double)> bodyWeights,
) {
  if (bodyWeights.isEmpty) {
    return const AchievementResult(
      progress: 0,
      label: 'Log your body weight',
      hidden: true,
    );
  }
  final ids = _liftIds(def.id);
  double weightOn(DateTime day) {
    var w = bodyWeights.first.$2;
    for (final (d, v) in bodyWeights) {
      if (dayOf(d).isAfter(day)) break;
      w = v;
    }
    return w;
  }

  DateTime? earned;
  var best = 0.0;
  for (final s in sessions) {
    for (final e in s.working) {
      if (!ids.contains(e.$2.id) ||
          e.$1.weightKg == null ||
          e.$1.reps == null) {
        continue;
      }
      final e1rm = estimatedOneRepMax(e.$1.weightKg!, e.$1.reps!);
      if (e1rm > best) best = e1rm;
      if (earned == null && e1rm >= def.threshold * weightOn(s.day)) {
        earned = s.day;
      }
    }
  }
  final target = def.threshold * bodyWeights.last.$2;
  final p = (best / target).clamp(0.0, 1.0);
  return AchievementResult(
    progress: earned != null ? 1 : p,
    label: '${(p * 100).floor()} %',
    earnedOn: earned,
  );
}
