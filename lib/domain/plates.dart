import 'dart:typed_data';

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

  static const minPlate = 0.25;
  static const maxWeight = 500.0;
  static const maxPairs = 10;
  static const maxSizes = 10;

  /// Null when [config] is acceptable, else the reason it is not.
  static String? validate(PlateConfig config) {
    bool okWeight(double v) => v.isFinite && v > 0 && v <= maxWeight;
    if (!okWeight(config.barWeight) || !okWeight(config.ezBarWeight)) {
      return 'Bar weight must be above 0';
    }
    if (config.inventory.length > maxSizes) {
      return 'At most $maxSizes plate sizes';
    }
    for (final e in config.inventory.entries) {
      if (!e.key.isFinite || e.key < minPlate || e.key > maxWeight) {
        return 'Plate sizes must be at least $minPlate';
      }
      if (e.value < 1 || e.value > maxPairs) {
        return 'Pairs must be 1-$maxPairs';
      }
    }
    return null;
  }

  /// Null when [raw] is malformed, so the caller can fall back to defaults.
  /// Sizes that round to nothing are dropped; pairs and sizes are capped.
  static Map<double, int>? decodeInventory(String raw) {
    if (raw.isEmpty) return {};
    final out = <double, int>{};
    for (final part in raw.split(',')) {
      final kv = part.split(':');
      if (kv.length != 2) return null;
      final size = double.tryParse(kv[0]);
      final pairs = int.tryParse(kv[1]);
      if (size == null || !size.isFinite || size <= 0) return null;
      if (pairs == null || pairs < 1) return null;
      if (size < minPlate) continue;
      if (out.length >= maxSizes && !out.containsKey(size)) continue;
      out[size] = pairs > maxPairs ? maxPairs : pairs;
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
/// Greedy largest-first; when that misses, the heaviest reachable load at or
/// below the target is used (never more than asked for; ties use fewer plates).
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
      if (e.value > 0 && c(e.key) > 0)
        (
          size: c(e.key),
          pairs: e.value > PlateConfig.maxPairs
              ? PlateConfig.maxPairs
              : e.value,
        ),
  ]..sort((a, b) => b.size.compareTo(a.size));

  var remaining = perSideTarget;
  final counts = List<int>.filled(sizes.length, 0);
  for (var i = 0; i < sizes.length; i++) {
    final n = (remaining ~/ sizes[i].size).clamp(0, sizes[i].pairs);
    counts[i] = n;
    remaining -= n * sizes[i].size;
  }

  if (remaining > 0) {
    final better = _bestAtOrBelow(sizes, perSideTarget);
    if (better != null) {
      for (var i = 0; i < counts.length; i++) {
        counts[i] = better[i];
      }
    }
  }

  final perSide = <double>[];
  var sideSum = 0;
  for (var i = 0; i < sizes.length; i++) {
    for (var k = 0; k < counts[i]; k++) {
      perSide.add(sizes[i].size / 100);
      sideSum += sizes[i].size;
    }
  }
  final exact = sideSum == perSideTarget && oddCentis == 0;
  final totalDisplay = (bar + 2 * sideSum) / 100;
  return PlateSolution(
    perSide: perSide,
    totalKg: toKg(totalDisplay, unit),
    exact: exact,
  );
}

/// Plate counts per entry of [sizes] (centis, largest first) whose per-side
/// sum is the largest at or below [limit]; ties use the fewest plates, then
/// the larger plates. A bounded knapsack over reachable sums, so it stays
/// fast at 10 sizes x 10 pairs. Null when the table would be unreasonably
/// big (the caller keeps its greedy, still at-or-below, answer).
List<int>? _bestAtOrBelow(List<({int size, int pairs})> sizes, int limit) {
  // Every reachable sum is a multiple of the sizes' GCD, so work in those
  // units: the table shrinks by that factor.
  var g = 0;
  for (final e in sizes) {
    g = g == 0 ? e.size : g.gcd(e.size);
  }
  if (g == 0) return null;
  final unitSizes = [for (final e in sizes) e.size ~/ g];
  final stock = Iterable.generate(sizes.length)
      .fold<int>(0, (a, i) => a + unitSizes[i] * sizes[i].pairs);
  final cap = limit ~/ g;
  final top = cap < stock ? cap : stock;
  final items = [
    for (var i = 0; i < sizes.length; i++)
      for (var k = 0; k < sizes[i].pairs; k++) i,
  ];
  final width = top + 1;
  if (items.length * width > 2000000) return null;
  const inf = 1 << 30;
  final plates = Int32List(width)..fillRange(1, width, inf);
  final took = Uint8List(items.length * width);
  for (var j = 0; j < items.length; j++) {
    final size = unitSizes[items[j]];
    final row = j * width;
    for (var s = top; s >= size; s--) {
      if (plates[s - size] + 1 <= plates[s]) {
        plates[s] = plates[s - size] + 1;
        took[row + s] = 1;
      }
    }
  }
  var best = top;
  while (plates[best] == inf) {
    best--;
  }
  final counts = List<int>.filled(sizes.length, 0);
  var s = best;
  for (var j = items.length - 1; j >= 0; j--) {
    if (took[j * width + s] == 1) {
      counts[items[j]]++;
      s -= unitSizes[items[j]];
    }
  }
  return counts;
}

String formatPlate(double v) {
  final s = v.toStringAsFixed(2);
  return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
}

/// The set entry hint line, or null when nothing should be shown.
String? plateLine(PlateSolution? s, WeightUnit unit) {
  if (s == null) return null;
  final load = s.perSide.isEmpty
      ? 'bar only'
      : 'per side: ${s.perSide.map(formatPlate).join(' + ')}';
  if (s.exact) return '🏋 $load';
  return '🏋 closest: ${formatPlate(toDisplay(s.totalKg, unit))} ${unit.name} — $load';
}
