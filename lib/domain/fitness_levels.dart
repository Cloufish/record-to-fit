import '../data/db.dart' show Exercise, WorkoutSet;
import 'best_set.dart';
import 'routine_phase.dart';
import 'set_type.dart';

/// The five components shown on the fitness radar.
enum FitnessComponent {
  strength('Muscular strength'),
  endurance('Muscular endurance'),
  cardio('Cardiovascular endurance'),
  flexibility('Flexibility'),
  bodyFat('Body fat composition');

  const FitnessComponent(this.label);
  final String label;
}

const notEnoughData = 'Not enough data yet';

/// Where a body fat reading comes from, best first.
enum BodyFatSource {
  entered('from body fat %'),
  tape('from tape estimate'),
  waist('from waist size');

  const BodyFatSource(this.label);
  final String label;
}

/// One source's readings per day (a lower value is better for all of them).
class BodyFatSeries {
  const BodyFatSeries(this.source, this.points);
  final BodyFatSource source;
  final List<(DateTime, double)> points;
}

/// A logged set together with what the levels need to know about its
/// exercise.
class LoggedSetFull {
  const LoggedSetFull({
    required this.exerciseId,
    required this.category,
    required this.setType,
    required this.completedAt,
    this.weightKg,
    this.reps,
    this.seconds,
    this.isWarmup = false,
  });

  factory LoggedSetFull.from(WorkoutSet s, Exercise e) => LoggedSetFull(
    exerciseId: s.exerciseId,
    category: e.category,
    setType: s.setType,
    weightKg: s.weightKg,
    reps: s.reps,
    seconds: s.seconds,
    isWarmup: s.isWarmup,
    completedAt: s.completedAt,
  );

  final String exerciseId;
  final String category;
  final SetType setType;
  final double? weightKg;
  final int? reps;
  final int? seconds;
  final bool isWarmup;
  final DateTime completedAt;
}

class ComponentLevel {
  const ComponentLevel({
    this.level,
    this.daysSinceActivity,
    this.stale = false,
    this.reason,
    this.nowValue,
    this.baseValue,
    this.changePct,
    this.source,
  });

  /// 0-100 (50 = same as 3 months ago); null when there is not enough data.
  final int? level;

  /// Days since the last qualifying set (or body fat estimate).
  final int? daysSinceActivity;

  /// Trained axes: inactive for more than 14 days (level is fading). Body
  /// fat: the latest estimate is older than 14 days.
  final bool stale;

  /// Why [level] is null.
  final String? reason;

  /// Metric values for the detail sheet (minutes per week, body fat %); null
  /// for axes whose metric is a relative change.
  final double? nowValue, baseValue;

  /// Relative change of the metric versus 3 months ago, in percent.
  final double? changePct;

  /// Body fat only: the source the level was computed from.
  final BodyFatSource? source;
}

const _nowDays = 28;
const _baseStart = 90;
const _baseEnd = 118;
const _graceDays = 14;
const _pointsPerWeek = 5;
const _secondsPerUntimedStretchSet = 30;

int _dayNumber(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

class _Metric {
  const _Metric(this.change, {this.now, this.base});
  final double change;
  final double? now, base;
}

typedef _MetricFn = _Metric? Function(
  List<LoggedSetFull> now,
  List<LoggedSetFull> base,
);

int _levelFromChange(double change) => (50 + 50 * change).clamp(0, 100).round();

/// Levels of all components as of [asOf]: pure and deterministic.
///
/// [sets] are every logged set (warm-ups included), [bodyFat] the readings of
/// each body fat source (the best source with data in both windows is used),
/// [phaseTags] the bundled cool-down tags.
Map<FitnessComponent, ComponentLevel> computeLevels({
  required DateTime asOf,
  required List<LoggedSetFull> sets,
  required List<BodyFatSeries> bodyFat,
  required Map<String, Set<RoutinePhase>> phaseTags,
}) {
  final today = _dayNumber(asOf);
  final past = [
    for (final s in sets)
      if (_dayNumber(s.completedAt) <= today) s,
  ];
  bool cooldown(LoggedSetFull s) =>
      phasesFor(s.exerciseId, phaseTags).contains(RoutinePhase.cooldown);
  bool isStretch(LoggedSetFull s) => s.category == 'stretching' || cooldown(s);

  // Endurance holds: timed, not cardio / stretching / cool-down.
  bool hold(LoggedSetFull s) =>
      !s.isWarmup &&
      s.setType == SetType.timed &&
      s.seconds != null &&
      s.category != 'cardio' &&
      !isStretch(s);

  bool enduranceSet(LoggedSetFull s) =>
      !s.isWarmup &&
      (s.setType == SetType.bodyweightReps ||
          hold(s) ||
          (s.setType != SetType.timed && (s.reps ?? 0) >= 12));

  return {
    FitnessComponent.strength: _trained(
      today,
      past,
      (s) =>
          !s.isWarmup &&
          s.setType == SetType.weightReps &&
          s.weightKg != null &&
          s.reps != null &&
          s.reps! <= 8,
      _strength,
    ),
    FitnessComponent.endurance: _trained(
      today,
      past,
      enduranceSet,
      (now, base) => _endurance(now, base, hold),
    ),
    FitnessComponent.cardio: _trained(
      today,
      past,
      (s) => s.category == 'cardio',
      (now, base) => _perWeek(now, base, (s) => s.category == 'cardio', (s) {
        return s.setType == SetType.timed ? (s.seconds ?? 0) : 0;
      }),
    ),
    FitnessComponent.flexibility: _trained(
      today,
      past,
      isStretch,
      (now, base) => _perWeek(now, base, isStretch, (s) {
        return s.setType == SetType.timed
            ? (s.seconds ?? 0)
            : _secondsPerUntimedStretchSet;
      }),
    ),
    FitnessComponent.bodyFat: _bodyFat(today, bodyFat),
  };
}

ComponentLevel _trained(
  int today,
  List<LoggedSetFull> sets,
  bool Function(LoggedSetFull) qualifies,
  _MetricFn metric,
) {
  var last = -1 << 31;
  var any = false;
  for (final s in sets) {
    if (!qualifies(s)) continue;
    any = true;
    final d = _dayNumber(s.completedAt);
    if (d > last) last = d;
  }
  if (!any) return const ComponentLevel(reason: notEnoughData);
  final since = today - last;
  final anchor = since <= _graceDays ? today : last;
  final nowSets = <LoggedSetFull>[], baseSets = <LoggedSetFull>[];
  for (final s in sets) {
    final ago = anchor - _dayNumber(s.completedAt);
    if (ago >= 0 && ago < _nowDays) {
      nowSets.add(s);
    } else if (ago >= _baseStart && ago < _baseEnd) {
      baseSets.add(s);
    }
  }
  final stale = since > _graceDays;
  final m = metric(nowSets, baseSets);
  if (m == null) {
    return ComponentLevel(
      daysSinceActivity: since,
      stale: stale,
      reason: notEnoughData,
    );
  }
  final decay = stale ? _pointsPerWeek * (since - _graceDays) / 7 : 0;
  final raw = 50 + 50 * m.change;
  return ComponentLevel(
    level: (raw - decay).clamp(0, 100).round(),
    daysSinceActivity: since,
    stale: stale,
    nowValue: m.now,
    baseValue: m.base,
    changePct: m.change * 100,
  );
}

double _mean(Iterable<double> v) => v.reduce((a, b) => a + b) / v.length;

Map<String, List<LoggedSetFull>> _byExercise(
  Iterable<LoggedSetFull> sets,
  bool Function(LoggedSetFull) keep,
) {
  final out = <String, List<LoggedSetFull>>{};
  for (final s in sets) {
    if (keep(s)) (out[s.exerciseId] ??= []).add(s);
  }
  return out;
}

_Metric? _strength(List<LoggedSetFull> now, List<LoggedSetFull> base) {
  bool keep(LoggedSetFull s) =>
      !s.isWarmup &&
      s.setType == SetType.weightReps &&
      s.weightKg != null &&
      s.reps != null;
  double best(List<LoggedSetFull> l) => l
      .map((s) => estimatedOneRepMax(s.weightKg!, s.reps!))
      .reduce((a, b) => a > b ? a : b);
  final n = _byExercise(now, keep), b = _byExercise(base, keep);
  final changes = <double>[];
  for (final id in n.keys) {
    final bs = b[id];
    if (bs == null) continue;
    final baseBest = best(bs);
    if (baseBest <= 0) continue;
    changes.add((best(n[id]!) - baseBest) / baseBest);
  }
  return changes.isEmpty ? null : _Metric(_mean(changes));
}

_Metric? _endurance(
  List<LoggedSetFull> now,
  List<LoggedSetFull> base,
  bool Function(LoggedSetFull) hold,
) {
  bool weighted(LoggedSetFull s) =>
      !s.isWarmup &&
      s.setType == SetType.weightReps &&
      s.weightKg != null &&
      (s.reps ?? 0) >= 12;
  bool bodyweight(LoggedSetFull s) =>
      !s.isWarmup && s.setType == SetType.bodyweightReps && s.reps != null;
  int maxOf(Iterable<int> v) => v.reduce((a, b) => a > b ? a : b);

  final changes = <double>[];
  void add(double nowBest, double baseBest) {
    if (baseBest > 0) changes.add((nowBest - baseBest) / baseBest);
  }

  final nw = _byExercise(now, weighted), bwt = _byExercise(base, weighted);
  for (final id in nw.keys) {
    final bs = bwt[id];
    if (bs == null) continue;
    final floor = bs.map((s) => s.weightKg!).reduce((a, b) => a > b ? a : b);
    final ns = nw[id]!.where((s) => s.weightKg! >= floor).toList();
    if (ns.isEmpty) continue;
    add(
      maxOf(ns.map((s) => s.reps!)).toDouble(),
      maxOf(bs.where((s) => s.weightKg! >= floor).map((s) => s.reps!))
          .toDouble(),
    );
  }
  for (final (keep, value)
      in <(bool Function(LoggedSetFull), int Function(LoggedSetFull))>[
        (bodyweight, (s) => s.reps!),
        (hold, (s) => s.seconds!),
      ]) {
    final n = _byExercise(now, keep), b = _byExercise(base, keep);
    for (final id in n.keys) {
      final bs = b[id];
      if (bs == null) continue;
      add(maxOf(n[id]!.map(value)).toDouble(), maxOf(bs.map(value)).toDouble());
    }
  }
  return changes.isEmpty ? null : _Metric(_mean(changes));
}

/// Minutes per week of the sets matching [keep] in each window.
_Metric? _perWeek(
  List<LoggedSetFull> now,
  List<LoggedSetFull> base,
  bool Function(LoggedSetFull) keep,
  int Function(LoggedSetFull) seconds,
) {
  double perWeek(List<LoggedSetFull> l) {
    var total = 0;
    for (final s in l) {
      if (keep(s)) total += seconds(s);
    }
    return total / 60 / (_nowDays / 7);
  }

  final hasNow = now.any(keep), hasBase = base.any(keep);
  if (!hasNow || !hasBase) return null;
  final n = perWeek(now), b = perWeek(base);
  if (b <= 0) return null;
  return _Metric((n - b) / b, now: n, base: b);
}

/// The most recent reading in the "now" and base windows of one source.
class _Picks {
  (int, double)? latest, now, base;
}

_Picks _pick(int today, List<(DateTime, double)> series) {
  final p = _Picks();
  for (final (date, v) in series) {
    final d = _dayNumber(date);
    final ago = today - d;
    if (ago < 0) continue;
    if (p.latest == null || d > p.latest!.$1) p.latest = (d, v);
    if (ago < _nowDays && (p.now == null || d > p.now!.$1)) p.now = (d, v);
    if (ago >= _baseStart &&
        ago < _baseEnd &&
        (p.base == null || d > p.base!.$1)) {
      p.base = (d, v);
    }
  }
  return p;
}

ComponentLevel _bodyFat(int today, List<BodyFatSeries> all) {
  final bySource = {for (final s in all) s.source: _pick(today, s.points)};
  for (final source in BodyFatSource.values) {
    final p = bySource[source];
    if (p == null || p.now == null || p.base == null || p.base!.$2 <= 0) {
      continue;
    }
    final since = today - p.latest!.$1;
    final change = (p.base!.$2 - p.now!.$2) / p.base!.$2;
    return ComponentLevel(
      level: _levelFromChange(change),
      daysSinceActivity: since,
      stale: since > _graceDays,
      nowValue: p.now!.$2,
      baseValue: p.base!.$2,
      changePct: (p.now!.$2 - p.base!.$2) / p.base!.$2 * 100,
      source: source,
    );
  }
  // No source has both windows: report staleness from the freshest reading.
  int? latest;
  for (final p in bySource.values) {
    final d = p.latest?.$1;
    if (d != null && (latest == null || d > latest)) latest = d;
  }
  if (latest == null) return const ComponentLevel(reason: notEnoughData);
  final since = today - latest;
  return ComponentLevel(
    daysSinceActivity: since,
    stale: since > _graceDays,
    reason: notEnoughData,
  );
}
