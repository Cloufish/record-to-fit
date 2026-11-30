/// One routine line as far as timing goes.
class EstimateItem {
  const EstimateItem({
    required this.sets,
    this.timedSeconds,
    required this.restSeconds,
  });

  final int sets;

  /// Target seconds per set for a timed exercise; null for rep-based ones.
  final int? timedSeconds;
  final int restSeconds;
}

/// Seconds spent moving between two exercises.
const changeoverSeconds = 60;

/// Base routine length in seconds, or null when there are no items.
/// Rep-based sets take [setSeconds]; every set is followed by its rest except
/// the very last set of the last item, and each change of exercise adds
/// [changeoverSeconds].
int? estimateRoutineSeconds(
  List<EstimateItem> items, {
  required int setSeconds,
}) {
  if (items.isEmpty) return null;
  var total = 0;
  for (final item in items) {
    total += item.sets * (item.timedSeconds ?? setSeconds);
    total += item.sets * item.restSeconds;
  }
  return total -
      items.last.restSeconds +
      changeoverSeconds * (items.length - 1);
}

/// Where a learned estimate comes from.
enum EstimateSource { own, others, none }

double _median(List<double> values) {
  final s = [...values]..sort();
  final mid = s.length ~/ 2;
  return s.length.isOdd ? s[mid] : (s[mid - 1] + s[mid]) / 2;
}

/// [baseSeconds] scaled by the median of the routine's own actual/base
/// ratios, else of the pooled ratios of all routines, else unchanged.
/// [samples] is how many ratios the scaling used.
({int seconds, EstimateSource source, int samples}) learnedEstimate(
  int baseSeconds,
  List<double> own,
  List<double> pooled,
) {
  if (own.isNotEmpty) {
    return (
      seconds: (baseSeconds * _median(own)).round(),
      source: EstimateSource.own,
      samples: own.length,
    );
  }
  if (pooled.isNotEmpty) {
    return (
      seconds: (baseSeconds * _median(pooled)).round(),
      source: EstimateSource.others,
      samples: pooled.length,
    );
  }
  return (seconds: baseSeconds, source: EstimateSource.none, samples: 0);
}

/// Ratios kept per routine.
const maxRatios = 5;

/// [list] with [ratio] appended, keeping the last [maxRatios]. A ratio
/// outside 0.5-3 (an overnight leftover, a mis-tap) is ignored.
List<double> pushRatio(List<double> list, double ratio) {
  if (!(ratio >= 0.5 && ratio <= 3)) return list;
  final all = [...list, ratio];
  return all.length > maxRatios ? all.sublist(all.length - maxRatios) : all;
}

/// "· based on your last 3 workouts", "· based on your other workouts", or
/// an empty string when nothing was learned.
String estimateLabel(EstimateSource source, int samples) => switch (source) {
  EstimateSource.own =>
    samples == 1
        ? '· based on your last workout'
        : '· based on your last $samples workouts',
  EstimateSource.others => '· based on your other workouts',
  EstimateSource.none => '',
};

/// "≈ 42 min" or "≈ 1 h 05 min", rounded to the nearest minute.
String formatEstimate(int seconds) {
  final minutes = (seconds / 60).round();
  if (minutes < 60) return '≈ $minutes min';
  return '≈ ${minutes ~/ 60} h ${(minutes % 60).toString().padLeft(2, '0')} min';
}
