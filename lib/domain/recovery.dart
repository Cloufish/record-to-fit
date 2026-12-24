import '../data/db.dart' show Exercise;
import 'muscle_volume.dart';
import 'muscles.dart';

/// How ready a muscle group is to be trained again.
enum RecoveryState { fresh, recovering, needsRest }

/// Hours for one set's fatigue to fade completely: larger muscle groups take
/// longer. A rule of thumb, not physiology: it only ranks what to train.
double recoveryHoursFor(MuscleGroup g) => switch (g) {
  MuscleGroup.chest ||
  MuscleGroup.back ||
  MuscleGroup.quads ||
  MuscleGroup.hamstrings ||
  MuscleGroup.glutes ||
  MuscleGroup.hips => 72,
  _ => 48,
};

/// Fatigue at or above this needs rest (about four hard sets today).
const double needsRestFatigue = 4;

/// Fatigue below this counts as fresh (under one recent set).
const double freshFatigue = 1;

/// One muscle group's recovery at a moment.
class GroupRecovery {
  const GroupRecovery({
    required this.group,
    required this.fatigue,
    required this.lastWorked,
    required this.freshAt,
  });

  final MuscleGroup group;

  /// Credited working sets, each fading linearly to 0 over the group's
  /// recovery time.
  final double fatigue;
  final DateTime? lastWorked;

  /// When fatigue drops under [freshFatigue]; null when already fresh.
  final DateTime? freshAt;

  RecoveryState get state => fatigue >= needsRestFatigue
      ? RecoveryState.needsRest
      : fatigue >= freshFatigue
      ? RecoveryState.recovering
      : RecoveryState.fresh;
}

/// Recovery per muscle group at [now] from recent [sets]. Warm-ups, cardio
/// and stretching don't tire a muscle; primary muscles count a full set,
/// secondary half. Groups never worked in the window are fresh, with no
/// [GroupRecovery.lastWorked].
Map<MuscleGroup, GroupRecovery> muscleRecovery(
  Iterable<MuscleSet> sets,
  DateTime now,
) {
  final credits = <MuscleGroup, List<(DateTime, double)>>{};
  for (final s in sets) {
    if (s.isWarmup || s.category == 'cardio' || s.category == 'stretching') {
      continue;
    }
    if (s.completedAt.isAfter(now)) continue;
    // A group gets the highest share any of its muscles has in the set.
    final share = <MuscleGroup, double>{};
    for (final m in s.secondary) {
      final g = groupOf(m);
      if ((share[g] ?? 0) < secondaryCredit) share[g] = secondaryCredit;
    }
    for (final m in s.primary) {
      share[groupOf(m)] = 1;
    }
    share.forEach(
      (g, f) => credits.putIfAbsent(g, () => []).add((s.completedAt, f)),
    );
  }

  double fatigueAt(MuscleGroup g, DateTime t) {
    final hours = recoveryHoursFor(g);
    var sum = 0.0;
    for (final (at, f) in credits[g] ?? const <(DateTime, double)>[]) {
      final age = t.difference(at).inMinutes / 60;
      if (age < 0 || age >= hours) continue;
      sum += f * (1 - age / hours);
    }
    return sum;
  }

  return {
    for (final g in MuscleGroup.values)
      g: () {
        final fatigue = fatigueAt(g, now);
        final times = [
          for (final (at, _) in credits[g] ?? const <(DateTime, double)>[])
            if (now.difference(at).inMinutes / 60 < recoveryHoursFor(g)) at,
        ];
        DateTime? freshAt;
        if (fatigue >= freshFatigue) {
          // Fatigue only falls from here; find the hour it drops under.
          final limit = recoveryHoursFor(g).ceil();
          for (var h = 1; h <= limit; h++) {
            final t = now.add(Duration(hours: h));
            if (fatigueAt(g, t) < freshFatigue) {
              freshAt = t;
              break;
            }
          }
        }
        return GroupRecovery(
          group: g,
          fatigue: fatigue,
          lastWorked: times.isEmpty
              ? null
              : times.reduce((a, b) => a.isAfter(b) ? a : b),
          freshAt: freshAt,
        );
      }(),
  };
}

/// Map shading 0..1 per muscle: its group's fatigue against needing rest.
Map<Muscle, double> recoveryIntensity(Map<MuscleGroup, GroupRecovery> r) => {
  for (final m in Muscle.values)
    if ((r[groupOf(m)]?.fatigue ?? 0) > 0)
      m: (r[groupOf(m)]!.fatigue / (needsRestFatigue * 1.5)).clamp(0.0, 1.0),
};

/// Groups that [exercises] work as a primary muscle and that still need
/// rest, in [MuscleGroup] order. Stretching and cardio don't count.
List<MuscleGroup> restingGroupsHit(
  Iterable<Exercise> exercises,
  Map<MuscleGroup, GroupRecovery> recovery,
) {
  final hit = <MuscleGroup>{
    for (final e in exercises)
      if (e.category != 'stretching' && e.category != 'cardio')
        for (final n in e.primaryMuscles)
          if (Muscle.fromDb(n) case final m?) groupOf(m),
  };
  return [
    for (final g in MuscleGroup.values)
      if (hit.contains(g) && recovery[g]?.state == RecoveryState.needsRest) g,
  ];
}
