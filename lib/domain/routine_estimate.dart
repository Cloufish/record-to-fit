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

/// Estimated routine length in seconds, or null when there are no items.
/// Rep-based sets take [setSeconds]; every set is followed by its rest except
/// the very last set of the last item.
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
  return total - items.last.restSeconds;
}

/// "≈ 42 min" or "≈ 1 h 05 min", rounded to the nearest minute.
String formatEstimate(int seconds) {
  final minutes = (seconds / 60).round();
  if (minutes < 60) return '≈ $minutes min';
  return '≈ ${minutes ~/ 60} h ${(minutes % 60).toString().padLeft(2, '0')} min';
}
