import '../data/db.dart' show WorkoutSet;
import 'best_set.dart';
import 'duration_format.dart';
import 'set_type.dart';
import 'units.dart';

/// What the exercise detail chart can plot, per session.
enum ExerciseMetric {
  heaviest('Heaviest weight'),
  oneRepMax('One rep max'),
  bestVolume('Best volume'),
  totalReps('# of reps'),
  mostReps('Most reps'),
  bestSet('Best set'),
  longest('Longest time'),
  totalTime('Total time'),
  lowestAssist('Lowest assistance');

  const ExerciseMetric(this.label);
  final String label;

  bool get lowerIsBetter => this == lowestAssist;
}

/// Button label; the rep total reads differently per set type.
String metricLabel(SetType type, ExerciseMetric m) =>
    m == ExerciseMetric.totalReps
    ? switch (type) {
        SetType.weightReps => '# of reps',
        SetType.assisted => 'Reps',
        _ => 'Total reps',
      }
    : m.label;

/// The metric buttons relevant to a set type. Best set (added weight x reps)
/// is only offered for bodyweight exercises that ever used added weight.
List<ExerciseMetric> metricsFor(SetType type, List<SessionSets> sessions) =>
    _metricsFor(type, sessionsOfType(type, sessions));

List<ExerciseMetric> _metricsFor(SetType type, List<SessionSets> sessions) =>
    switch (type) {
      SetType.weightReps => const [
        ExerciseMetric.heaviest,
        ExerciseMetric.oneRepMax,
        ExerciseMetric.bestVolume,
        ExerciseMetric.totalReps,
      ],
      SetType.bodyweightReps => [
        ExerciseMetric.mostReps,
        ExerciseMetric.totalReps,
        if (sessions.any(
          (s) => s.$2.any((w) => !w.isWarmup && (w.weightKg ?? 0) > 0),
        ))
          ExerciseMetric.bestSet,
      ],
      SetType.timed => const [ExerciseMetric.longest, ExerciseMetric.totalTime],
      SetType.assisted => const [
        ExerciseMetric.lowestAssist,
        ExerciseMetric.totalReps,
      ],
    };

/// One value per session for [metric], sorted by date ascending. Warm-ups are
/// ignored; sessions without a usable working set are skipped. Only sets
/// logged as [type] count. Volume metrics rank sets by [load] (body weight
/// included); the other metrics use the logged values.
List<SessionBest> metricPerSession(
  SetType type,
  ExerciseMetric metric,
  List<SessionSets> allSessions, {
  WeightUnit unit = WeightUnit.kg,
  SetLoad load = loggedLoadKg,
}) {
  final sessions = sessionsOfType(type, allSessions);
  switch (metric) {
    case ExerciseMetric.heaviest:
    case ExerciseMetric.mostReps:
    case ExerciseMetric.longest:
    case ExerciseMetric.lowestAssist:
      return bestPerSession(type, sessions, unit: unit);
    case ExerciseMetric.oneRepMax:
      return e1rmPerSession(sessions, unit: unit);
    case ExerciseMetric.bestVolume:
      return _perSession(sessions, (sets, date) {
        WorkoutSet? top;
        for (final s in sets) {
          if (s.weightKg == null || s.reps == null) continue;
          if (top == null || load(s) > load(top)) top = s;
        }
        if (top == null) return null;
        return SessionBest(
          date: date,
          value: toDisplay(load(top), unit),
          label:
              '${formatWeight(load(top), unit)} '
              '(${formatWeight(top.weightKg!, unit)} × ${top.reps})',
        );
      });
    case ExerciseMetric.bestSet:
      return _perSession(sessions, (sets, date) {
        WorkoutSet? top;
        for (final s in sets) {
          if ((s.weightKg ?? 0) <= 0 || s.reps == null) continue;
          if (top == null || load(s) > load(top)) top = s;
        }
        if (top == null) return null;
        final counted = load(top);
        final shown = counted == loggedLoadKg(top)
            ? ''
            : ' (${formatWeight(counted, unit)})';
        return SessionBest(
          date: date,
          value: toDisplay(counted, unit),
          label: '+${formatWeight(top.weightKg!, unit)} × ${top.reps}$shown',
        );
      });
    case ExerciseMetric.totalReps:
      return _perSession(sessions, (sets, date) {
        final reps = [
          for (final s in sets)
            if (s.reps != null) s.reps!,
        ];
        if (reps.isEmpty) return null;
        final total = reps.reduce((a, b) => a + b);
        return SessionBest(
          date: date,
          value: total.toDouble(),
          label: '$total reps',
        );
      });
    case ExerciseMetric.totalTime:
      return _perSession(sessions, (sets, date) {
        final secs = [
          for (final s in sets)
            if (s.seconds != null) s.seconds!,
        ];
        if (secs.isEmpty) return null;
        final total = secs.reduce((a, b) => a + b);
        return SessionBest(
          date: date,
          value: total.toDouble(),
          label: formatDuration(total),
        );
      });
  }
}

List<SessionBest> _perSession(
  List<SessionSets> sessions,
  SessionBest? Function(List<WorkoutSet> working, DateTime date) pick,
) {
  final out = <SessionBest>[];
  for (final (date, all) in sessions) {
    final b = pick([
      for (final s in all)
        if (!s.isWarmup) s,
    ], date);
    if (b != null) out.add(b);
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}

/// Points that strictly beat every earlier point (the first never counts).
/// Expects [points] sorted by date ascending.
Set<SessionBest> personalRecords(
  List<SessionBest> points, {
  bool lowerIsBetter = false,
}) {
  final out = <SessionBest>{};
  SessionBest? best;
  for (final p in points) {
    if (best != null &&
        (lowerIsBetter ? p.value < best.value : p.value > best.value)) {
      out.add(p);
    }
    if (best == null ||
        (lowerIsBetter ? p.value < best.value : p.value > best.value)) {
      best = p;
    }
  }
  return out;
}

/// Points within the last [weeks] weeks of [now]; everything when null.
List<SessionBest> withinRange(
  List<SessionBest> points,
  int? weeks,
  DateTime now,
) {
  if (weeks == null) return points;
  final from = DateTime(now.year, now.month, now.day - 7 * weeks);
  return [
    for (final p in points)
      if (!p.date.isBefore(from)) p,
  ];
}
