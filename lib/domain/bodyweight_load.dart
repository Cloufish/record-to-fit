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
