import '../data/db.dart' show WorkoutSet;
import 'duration_format.dart';
import 'set_type.dart';
import 'units.dart';

/// Epley estimated one-rep max.
double estimatedOneRepMax(double kg, int reps) =>
    reps <= 1 ? kg : kg * (1 + reps / 30);

class SessionBest {
  const SessionBest({
    required this.date,
    required this.value,
    required this.label,
  });

  final DateTime date;

  /// In the display unit for weight types (reps / seconds otherwise).
  final double value;
  final String label;
}

typedef SessionSets = (DateTime, List<WorkoutSet>);

/// [sessions] reduced to the sets logged as [type]; sessions left without a
/// set are dropped. Charts and records never mix seconds with reps.
List<SessionSets> sessionsOfType(SetType type, List<SessionSets> sessions) => [
  for (final (date, all) in sessions)
    if (all.any((s) => s.setType == type))
      (
        date,
        [
          for (final s in all)
            if (s.setType == type) s,
        ],
      ),
];

/// Set types with at least one working set in [sessions]: [first] (when
/// present), then the rest in declaration order.
List<SetType> setTypesIn(List<SessionSets> sessions, SetType first) {
  final present = {
    for (final (_, all) in sessions)
      for (final s in all)
        if (!s.isWarmup) s.setType,
  };
  return [
    if (present.contains(first)) first,
    for (final t in SetType.values)
      if (t != first && present.contains(t)) t,
  ];
}

/// The type a chart or records view shows: the [choice] when the history has
/// it, else [own], else the first type that has data.
SetType viewSetType(SetType own, List<SessionSets> sessions, SetType? choice) {
  final types = setTypesIn(sessions, own);
  if (choice != null && types.contains(choice)) return choice;
  if (types.isEmpty || types.contains(own)) return own;
  return types.first;
}

/// Volume of one set in kg; the default counts logged weight x reps only.
typedef SetLoad = double Function(WorkoutSet s);

double loggedLoadKg(WorkoutSet s) => (s.weightKg ?? 0) * (s.reps ?? 0);

/// Best working set per session, sorted by date ascending. Warm-ups are
/// ignored and sessions without a usable working set are skipped.
List<SessionBest> bestPerSession(
  SetType type,
  List<SessionSets> sessions, {
  WeightUnit unit = WeightUnit.kg,
}) {
  final out = <SessionBest>[];
  for (final (date, all) in sessions) {
    final sets = all.where((s) => !s.isWarmup).toList();
    SessionBest? best;
    switch (type) {
      case SetType.weightReps:
        WorkoutSet? top;
        for (final s in sets) {
          if (s.weightKg == null) continue;
          if (top == null || s.weightKg! > top.weightKg!) top = s;
        }
        if (top != null) {
          best = SessionBest(
            date: date,
            value: toDisplay(top.weightKg!, unit),
            label: '${formatWeight(top.weightKg!, unit)} × ${top.reps ?? 0}',
          );
        }
      case SetType.bodyweightReps:
        WorkoutSet? top;
        for (final s in sets) {
          if (s.reps == null) continue;
          if (top == null || s.reps! > top.reps!) top = s;
        }
        if (top != null) {
          final extra = (top.weightKg ?? 0) > 0
              ? ' (+${formatWeight(top.weightKg!, unit)})'
              : '';
          best = SessionBest(
            date: date,
            value: top.reps!.toDouble(),
            label: '${top.reps} reps$extra',
          );
        }
      case SetType.assisted:
        WorkoutSet? top;
        for (final s in sets) {
          if (s.weightKg == null) continue;
          if (top == null || s.weightKg! < top.weightKg!) top = s;
        }
        if (top != null) {
          best = SessionBest(
            date: date,
            value: toDisplay(top.weightKg!, unit),
            label:
                'assist ${formatWeight(top.weightKg!, unit)} × '
                '${top.reps ?? 0}',
          );
        }
      case SetType.timed:
        WorkoutSet? top;
        for (final s in sets) {
          if (s.seconds == null) continue;
          if (top == null || s.seconds! > top.seconds!) top = s;
        }
        if (top != null) {
          best = SessionBest(
            date: date,
            value: top.seconds!.toDouble(),
            label: formatDuration(top.seconds!),
          );
        }
    }
    if (best != null) out.add(best);
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}

/// Best estimated 1RM per session (weight x reps sets only).
List<SessionBest> e1rmPerSession(
  List<SessionSets> sessions, {
  WeightUnit unit = WeightUnit.kg,
}) {
  final out = <SessionBest>[];
  for (final (date, all) in sessions) {
    double? top;
    for (final s in all) {
      if (s.isWarmup || s.weightKg == null || s.reps == null) continue;
      final e = estimatedOneRepMax(s.weightKg!, s.reps!);
      if (top == null || e > top) top = e;
    }
    if (top != null) {
      out.add(
        SessionBest(
          date: date,
          value: toDisplay(top, unit),
          label: '${formatWeight(top, unit)} e1RM',
        ),
      );
    }
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}

/// The last entry if strictly better than all earlier ones (needs at least
/// one earlier entry). For assisted exercises lower is better.
SessionBest? latestIfPersonalBest(
  List<SessionBest> history, {
  bool lowerIsBetter = false,
}) {
  if (history.length < 2) return null;
  final last = history.last;
  for (final b in history.take(history.length - 1)) {
    if (lowerIsBetter ? last.value >= b.value : last.value <= b.value) {
      return null;
    }
  }
  return last;
}
