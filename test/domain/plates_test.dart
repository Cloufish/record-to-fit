import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/plates.dart';
import 'package:record_to_fit/domain/units.dart';

void main() {
  final kg = PlateConfig.defaults(WeightUnit.kg);
  final lb = PlateConfig.defaults(WeightUnit.lb);

  PlateSolution? kgSolve(double target, {Map<double, int>? inv}) => platesFor(
    target,
    barKg: 20,
    inventory: inv ?? kg.inventory,
    unit: WeightUnit.kg,
  );

  test('exact combination, largest first', () {
    final s = kgSolve(97.5)!; // 38.75 per side
    expect(s.exact, isTrue);
    expect(s.perSide, [25, 10, 2.5, 1.25]);
    expect(s.totalKg, closeTo(97.5, 1e-9));
  });

  test('bar only and below the bar', () {
    final s = kgSolve(20)!;
    expect(s.perSide, isEmpty);
    expect(s.exact, isTrue);
    expect(plateLine(s, WeightUnit.kg), '🏋 bar only');
    expect(kgSolve(15), isNull);
    expect(plateLine(null, WeightUnit.kg), isNull);
  });

  test('inventory limits: only 1 pair of 25s', () {
    final s = kgSolve(
      120,
      inv: {25: 1, 20: 1, 10: 4},
    )!; // 50 per side, greedy misses
    expect(s.exact, isTrue);
    expect(s.perSide, [20, 10, 10, 10]);
  });

  test('greedy miss is rescued by search', () {
    // 30 per side with one 25 and three 10s: greedy takes 25 then fails.
    final s = kgSolve(80, inv: {25: 1, 10: 3})!;
    expect(s.exact, isTrue);
    expect(s.perSide, [10, 10, 10]);
  });

  test('closest prefers below on a tie and reports it', () {
    // Smallest plate 2.5: 81 kg target -> 30.5 per side; 30 (80 kg) vs 32.5.
    final s = kgSolve(81, inv: {25: 1, 5: 1, 2.5: 1})!;
    expect(s.exact, isFalse);
    expect(s.totalKg, 80);
    expect(plateLine(s, WeightUnit.kg), '🏋 closest: 80 kg — per side: 25 + 5');
  });

  test('closest goes above when that is strictly nearer', () {
    final s = kgSolve(52, inv: {25: 1, 5: 1})!; // 16 per side: 5 vs 25
    expect(s.exact, isFalse);
    expect(s.totalKg, 70);
    expect(s.perSide, [25]);
  });

  test('an exact tie between two loads goes to the lighter one', () {
    final s = kgSolve(82.5, inv: {25: 1, 5: 1, 2.5: 1})!; // 31.25 per side
    expect(s.totalKg, 80);
  });

  test('line formatting', () {
    expect(plateLine(kgSolve(100), WeightUnit.kg), '🏋 per side: 25 + 15');
  });

  test('lb defaults with a 45 lb bar', () {
    final s = platesFor(
      toKg(225, WeightUnit.lb),
      barKg: toKg(45, WeightUnit.lb),
      inventory: lb.inventory,
      unit: WeightUnit.lb,
    )!;
    expect(s.exact, isTrue);
    expect(s.perSide, [45, 45]);
    expect(plateLine(s, WeightUnit.lb), '🏋 per side: 45 + 45');
  });

  test('lb closest reports lb', () {
    final s = platesFor(
      toKg(136, WeightUnit.lb),
      barKg: toKg(45, WeightUnit.lb),
      inventory: lb.inventory,
      unit: WeightUnit.lb,
    )!;
    expect(s.exact, isFalse);
    expect(plateLine(s, WeightUnit.lb), '🏋 closest: 135 lb — per side: 45');
  });

  test('EZ bar weight changes the load', () {
    final s = platesFor(
      40,
      barKg: 10,
      inventory: kg.inventory,
      unit: WeightUnit.kg,
    )!;
    expect(s.perSide, [15]);
  });

  test('inventory encoding round trips and rejects junk', () {
    final inv = {25.0: 4, 1.25: 2};
    expect(PlateConfig.encodeInventory(inv), '25:4,1.25:2');
    expect(PlateConfig.decodeInventory('25:4,1.25:2'), inv);
    expect(PlateConfig.decodeInventory('x'), isNull);
    expect(PlateConfig.decodeInventory('5:0'), isNull);
    expect(PlateConfig.decodeInventory(''), isEmpty);
  });
}
