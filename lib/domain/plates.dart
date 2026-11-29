import 'units.dart';

/// Bar weights and plate stock in the user's display unit (kg or lb).
class PlateConfig {
  const PlateConfig({
    required this.barWeight,
    required this.ezBarWeight,
    required this.inventory,
  });

  /// Barbell and EZ bar weight in the display unit.
  final double barWeight;
  final double ezBarWeight;

  /// Pairs available per plate size (size in the display unit).
  final Map<double, int> inventory;

  static PlateConfig defaults(WeightUnit unit) => unit == WeightUnit.kg
      ? PlateConfig(
          barWeight: 20,
          ezBarWeight: 10,
          inventory: {25: 4, 20: 4, 15: 4, 10: 4, 5: 4, 2.5: 4, 1.25: 4},
        )
      : PlateConfig(
          barWeight: 45,
          ezBarWeight: 25,
          inventory: {45: 4, 35: 4, 25: 4, 10: 4, 5: 4, 2.5: 4},
        );

  PlateConfig copyWith({
    double? barWeight,
    double? ezBarWeight,
    Map<double, int>? inventory,
  }) => PlateConfig(
    barWeight: barWeight ?? this.barWeight,
    ezBarWeight: ezBarWeight ?? this.ezBarWeight,
    inventory: inventory ?? this.inventory,
  );

  /// Compact storage form: "25:4,20:4".
  static String encodeInventory(Map<double, int> inventory) =>
      [for (final e in inventory.entries) '${_num(e.key)}:${e.value}']
          .join(',');

  /// Null when [raw] is malformed, so the caller can fall back to defaults.
  static Map<double, int>? decodeInventory(String raw) {
    if (raw.isEmpty) return {};
    final out = <double, int>{};
    for (final part in raw.split(',')) {
      final kv = part.split(':');
      if (kv.length != 2) return null;
      final size = double.tryParse(kv[0]);
      final pairs = int.tryParse(kv[1]);
      if (size == null || size <= 0 || pairs == null || pairs < 1) return null;
      out[size] = pairs;
    }
    return out;
  }

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  bool operator ==(Object other) =>
      other is PlateConfig &&
      other.barWeight == barWeight &&
      other.ezBarWeight == ezBarWeight &&
      other.inventory.length == inventory.length &&
      inventory.entries.every((e) => other.inventory[e.key] == e.value);

  @override
  int get hashCode => Object.hash(
    barWeight,
    ezBarWeight,
    Object.hashAll(inventory.entries.map((e) => Object.hash(e.key, e.value))),
  );
}

/// Plates to load on each side of the bar.
class PlateSolution {
  const PlateSolution({
    required this.perSide,
    required this.totalKg,
    required this.exact,
  });

  /// Plate sizes in the display unit, largest first.
  final List<double> perSide;

  /// What the loaded bar actually weighs.
  final double totalKg;

  /// False when the target could not be reached with the available plates.
  final bool exact;
}

/// Plates per side for [targetKg] on a bar of [barKg], using [inventory]
/// (plate size in [unit] -> pairs). Null when the target is below the bar.
///
/// Greedy largest-first; when that misses, the closest reachable weight is
/// searched (ties go to the lighter load, then fewer plates).
PlateSolution? platesFor(
  double targetKg, {
  required double barKg,
  required Map<double, int> inventory,
  required WeightUnit unit,
}) {
  // Work in hundredths of the display unit to dodge float drift.
  int c(double v) => (v * 100).round();
  final bar = c(toDisplay(barKg, unit));
  final target = c(toDisplay(targetKg, unit));
  if (target < bar) return null;
  final perSideTarget = (target - bar) ~/ 2;
  final oddCentis = (target - bar) % 2;

  final sizes = [
    for (final e in inventory.entries)
      if (e.value > 0) (size: c(e.key), pairs: e.value),
  ]..sort((a, b) => b.size.compareTo(a.size));

  var remaining = perSideTarget;
  final counts = List<int>.filled(sizes.length, 0);
  for (var i = 0; i < sizes.length; i++) {
    final n = (remaining ~/ sizes[i].size).clamp(0, sizes[i].pairs);
    counts[i] = n;
    remaining -= n * sizes[i].size;
  }
  var exact = remaining == 0 && oddCentis == 0;

  if (!exact) {
    // Exhaustive search of the (small) inventory for the closest total.
    var bestDiff = 1 << 30;
    var bestSum = 0;
    var bestPlates = 1 << 30;
    var best = List<int>.filled(sizes.length, 0);
    final cur = List<int>.filled(sizes.length, 0);
    void search(int i, int sum, int plates) {
      if (i == sizes.length) {
        final diff = (sum * 2 - (perSideTarget * 2 + oddCentis)).abs();
        final better =
            diff < bestDiff ||
            (diff == bestDiff &&
                (sum < bestSum || (sum == bestSum && plates < bestPlates)));
        if (better) {
          bestDiff = diff;
          bestSum = sum;
          bestPlates = plates;
          best = List.of(cur);
        }
        return;
      }
      for (var n = sizes[i].pairs; n >= 0; n--) {
        cur[i] = n;
        search(i + 1, sum + n * sizes[i].size, plates + n);
      }
      cur[i] = 0;
    }

    search(0, 0, 0);
    for (var i = 0; i < counts.length; i++) {
      counts[i] = best[i];
    }
    exact = bestDiff == 0;
  }

  final perSide = <double>[];
  var sideSum = 0;
  for (var i = 0; i < sizes.length; i++) {
    for (var k = 0; k < counts[i]; k++) {
      perSide.add(sizes[i].size / 100);
      sideSum += sizes[i].size;
    }
  }
  final totalDisplay = (bar + 2 * sideSum) / 100;
  return PlateSolution(
    perSide: perSide,
    totalKg: toKg(totalDisplay, unit),
    exact: exact,
  );
}

String _fmt(double v) {
  final s = v.toStringAsFixed(2);
  return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
}

/// The set entry hint line, or null when nothing should be shown.
String? plateLine(PlateSolution? s, WeightUnit unit) {
  if (s == null) return null;
  final load = s.perSide.isEmpty
      ? 'bar only'
      : 'per side: ${s.perSide.map(_fmt).join(' + ')}';
  if (s.exact) return '🏋 $load';
  return '🏋 closest: ${_fmt(toDisplay(s.totalKg, unit))} ${unit.name} — $load';
}
