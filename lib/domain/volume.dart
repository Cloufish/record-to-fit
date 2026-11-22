import 'muscles.dart';

/// 1 if a primary muscle is in [g], else 0.5 if a secondary is, else 0.
double groupCredit(MuscleGroup g, List<Muscle> primary, List<Muscle> secondary) {
  if (primary.any((m) => groupOf(m) == g)) return 1;
  if (secondary.any((m) => groupOf(m) == g)) return 0.5;
  return 0;
}

class PlannedItem {
  const PlannedItem(this.primary, this.secondary, this.sets, this.timesPerWeek);

  final List<Muscle> primary;
  final List<Muscle> secondary;
  final int sets;
  final int timesPerWeek;
}

class LoggedSet {
  const LoggedSet(this.primary, this.secondary, this.isWarmup, this.completedAt);

  final List<Muscle> primary;
  final List<Muscle> secondary;
  final bool isWarmup;
  final DateTime completedAt;
}

Map<MuscleGroup, double> _zeros() => {for (final g in MuscleGroup.values) g: 0};

/// Weekly sets per group across [items] (every group always present).
Map<MuscleGroup, double> plannedWeeklySets(List<PlannedItem> items) {
  final r = _zeros();
  for (final i in items) {
    for (final g in MuscleGroup.values) {
      r[g] = r[g]! + groupCredit(g, i.primary, i.secondary) * i.sets * i.timesPerWeek;
    }
  }
  return r;
}

/// Non-warm-up sets completed in `(now - 7 days, now]`, per group.
Map<MuscleGroup, double> actualSets(List<LoggedSet> sets, {required DateTime now}) {
  final from = now.subtract(const Duration(days: 7));
  final r = _zeros();
  for (final s in sets) {
    if (s.isWarmup) continue;
    if (!s.completedAt.isAfter(from) || s.completedAt.isAfter(now)) continue;
    for (final g in MuscleGroup.values) {
      r[g] = r[g]! + groupCredit(g, s.primary, s.secondary);
    }
  }
  return r;
}

enum VolumeStatus { ok, low, missing, notTracked }

VolumeStatus statusFor(double sets, int? threshold) {
  if (threshold == null) return VolumeStatus.notTracked;
  if (sets <= 0) return VolumeStatus.missing;
  if (sets < threshold) return VolumeStatus.low;
  return VolumeStatus.ok;
}
