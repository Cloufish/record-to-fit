import '../data/db.dart' show Exercise, WorkoutSet;
import 'plan.dart';
import 'set_type.dart';

/// Share of body weight an exercise moves, from keywords in its name. The
/// first matching rule wins, so "knee push-up" and "pistol squat" resolve
/// before the broader "push-up" and "squat".
double defaultShareFor(String name) {
  final n = name.toLowerCase();
  bool has(List<String> keys) => keys.any(n.contains);
  if (has(['knee push'])) return 0.5;
  if (has(['push-up', 'pushup', 'push up'])) return 0.65;
  if (has([
    'pull-up',
    'pullup',
    'pull up',
    'chin-up',
    'chinup',
    'chin up',
    'dip',
    'muscle-up',
    'muscle up',
  ])) {
    return 1.0;
  }
  if (has(['inverted row'])) return 0.6;
  if (has(['pistol'])) return 0.85;
  if (has(['squat', 'lunge'])) return 0.7;
  if (has(['sit-up', 'situp', 'crunch'])) return 0.3;
  return 0.7;
}

/// Seconds of a hold that count as one rep.
const double secondsPerRep = 3;

/// Volume of one set in kg, counting body weight for bodyweight, assisted
/// and timed-hold sets. Without [bodyWeightKg] only the logged weight counts.
/// Timed sets of cardio and stretching give 0.
double effectiveLoadKg({
  required SetType type,
  required String? category,
  double? weightKg,
  int? reps,
  int? seconds,
  required double share,
  double? bodyWeightKg,
}) {
  final w = weightKg ?? 0;
  final bw = bodyWeightKg == null ? null : share * bodyWeightKg;
  switch (type) {
    case SetType.weightReps:
      return w * (reps ?? 0);
    case SetType.bodyweightReps:
      return ((bw ?? 0) + w) * (reps ?? 0);
    case SetType.assisted:
      if (bw == null) return 0; // assistance alone is not load
      final load = bw - w;
      return (load < 0 ? 0.0 : load) * (reps ?? 0);
    case SetType.timed:
      if (category == 'cardio' || category == 'stretching') return 0;
      return ((bw ?? 0) + w) * (seconds ?? 0) / secondsPerRep;
  }
}

/// Body weight in force on [day]: the latest entry on or before that day,
/// else the earliest later one, else null.
///
/// [history] must be sorted ascending by date (binary search).
double? bodyWeightOn(DateTime day, List<(DateTime, double)> history) {
  final d = dayOf(day);
  // First index whose day is after [d].
  var lo = 0;
  var hi = history.length;
  while (lo < hi) {
    final mid = (lo + hi) >> 1;
    if (dayOf(history[mid].$1).isAfter(d)) {
      hi = mid;
    } else {
      lo = mid + 1;
    }
  }
  if (lo > 0) return history[lo - 1].$2;
  return history.isEmpty ? null : history.first.$2;
}

/// Volume of one logged [s] of an exercise, body weight on the set's day
/// included. [share] defaults to the keyword share of [name]; [history] must
/// be sorted ascending (see [bodyWeightOn]).
double setLoadKg(
  WorkoutSet s, {
  required String name,
  required String? category,
  double? share,
  List<(DateTime, double)> history = const [],
}) {
  // Plain weight x reps needs neither share nor body weight.
  if (s.setType == SetType.weightReps) {
    return (s.weightKg ?? 0) * (s.reps ?? 0);
  }
  return effectiveLoadKg(
    type: s.setType,
    category: category,
    weightKg: s.weightKg,
    reps: s.reps,
    seconds: s.seconds,
    share: share ?? defaultShareFor(name),
    bodyWeightKg: bodyWeightOn(s.completedAt, history),
  );
}

/// Total volume of a workout's working sets in kg (warm-ups excluded), with
/// body weight counted. [shares] holds the owner's share overrides by
/// exercise id; [history] must be sorted ascending.
double workoutVolumeKg(
  Iterable<(WorkoutSet, Exercise)> sets, {
  Map<String, double> shares = const {},
  List<(DateTime, double)> history = const [],
}) {
  var total = 0.0;
  for (final (s, e) in sets) {
    if (s.isWarmup) continue;
    total += setLoadKg(
      s,
      name: e.name,
      category: e.category,
      share: shares[e.id],
      history: history,
    );
  }
  return total;
}
