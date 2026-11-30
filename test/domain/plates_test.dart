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

  test('closest reports the load at or below the target', () {
    // 81 kg -> 30.5 per side; reachable 30 (80 kg) or 32.5 (85 kg).
    final s = kgSolve(81, inv: {25: 1, 5: 1, 2.5: 1})!;
    expect(s.exact, isFalse);
    expect(s.totalKg, 80);
    expect(plateLine(s, WeightUnit.kg), '🏋 closest: 80 kg — per side: 25 + 5');
  });

  test('never suggests more than the target, even when above is nearer', () {
    final s = kgSolve(52, inv: {25: 1, 5: 1})!; // 16 per side: 5 vs 25
    expect(s.exact, isFalse);
    expect(s.totalKg, 30);
    expect(s.perSide, [5]);
  });

  test('a target below every plate falls back to the bar alone', () {
    final s = kgSolve(21, inv: {25: 1})!;
    expect(s.perSide, isEmpty);
    expect(s.totalKg, 20);
    expect(s.exact, isFalse);
  });

  test('ties go to fewer plates', () {
    // 30 per side: 15 + 15 (2 plates) beats 10 + 10 + 10 (3 plates).
    final s = kgSolve(80, inv: {15: 2, 10: 3})!;
    expect(s.perSide, [15, 15]);
  });

  test('sizes that round to zero are ignored instead of crashing', () {
    final s = kgSolve(60, inv: {0.004: 4, 20: 1})!;
    expect(s.perSide, [20]);
    expect(s.exact, isTrue);
  });

  test('worst-case inventory (10 sizes x 10 pairs) stays fast', () {
    final inv = {for (var i = 1; i <= 10; i++) i * 1.25 + 0.1: 10};
    final sw = Stopwatch()..start();
    final s = kgSolve(333.3, inv: inv)!;
    expect(s.totalKg, lessThanOrEqualTo(333.3));
    expect(sw.elapsedMilliseconds, lessThan(2000));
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

  test(
    'decode drops tiny sizes, rejects non-finite, clamps pairs and sizes',
    () {
      expect(PlateConfig.decodeInventory('0.004:3,5:2'), {5.0: 2});
      expect(PlateConfig.decodeInventory('NaN:2'), isNull);
      expect(PlateConfig.decodeInventory('Infinity:2'), isNull);
      expect(PlateConfig.decodeInventory('5:99'), {5.0: PlateConfig.maxPairs});
      final many = [for (var i = 1; i <= 15; i++) '${i * 0.5}:1'].join(',');
      expect(PlateConfig.decodeInventory(many)!.length, PlateConfig.maxSizes);
    },
  );

  test('validate rejects bad inventories and bar weights', () {
    expect(PlateConfig.validate(kg), isNull);
    expect(PlateConfig.validate(kg.copyWith(barWeight: double.nan)), isNotNull);
    expect(
      PlateConfig.validate(kg.copyWith(ezBarWeight: double.infinity)),
      isNotNull,
    );
    expect(
      PlateConfig.validate(kg.copyWith(inventory: {double.nan: 1})),
      isNotNull,
    );
    expect(PlateConfig.validate(kg.copyWith(inventory: {0.1: 1})), isNotNull);
    expect(PlateConfig.validate(kg.copyWith(inventory: {5: 11})), isNotNull);
    expect(PlateConfig.validate(kg.copyWith(inventory: {5: 0})), isNotNull);
    expect(
      PlateConfig.validate(
        kg.copyWith(inventory: {for (var i = 1; i <= 11; i++) i * 1.0: 1}),
      ),
      isNotNull,
    );
  });

  test('inventory encoding round trips and rejects junk', () {
    final inv = {25.0: 4, 1.25: 2};
    expect(PlateConfig.encodeInventory(inv), '25:4,1.25:2');
    expect(PlateConfig.decodeInventory('25:4,1.25:2'), inv);
    expect(PlateConfig.decodeInventory('x'), isNull);
    expect(PlateConfig.decodeInventory('5:0'), isNull);
    expect(PlateConfig.decodeInventory(''), isEmpty);
  });

  test('an 8000 kg target with 10x10 stock returns fast, at or below', () {
    final inv = {for (var i = 1; i <= 10; i++) i * 1.25: 10};
    final sw = Stopwatch()..start();
    final s = kgSolve(8000, inv: inv)!;
    expect(sw.elapsedMilliseconds, lessThan(1000));
    expect(s.totalKg, lessThanOrEqualTo(8000));
  });

  test('awkward sizes with no common factor stay bounded and below target', () {
    final inv = {for (var i = 1; i <= 10; i++) i * 1.37 + 0.01: 10};
    final sw = Stopwatch()..start();
    final s = kgSolve(8000, inv: inv)!;
    expect(sw.elapsedMilliseconds, lessThan(2000));
    expect(s.totalKg, lessThanOrEqualTo(8000));
  });

  test('GCD scaling gives the same answers on 1.25-multiple plates', () {
    // Per side 30.625 -> best at or below with {25,5,2.5,1.25}: 30 (25 + 5).
    final s = kgSolve(81.25, inv: {25: 1, 5: 1, 2.5: 1, 1.25: 1})!;
    expect(s.perSide, [25, 5]);
    expect(s.totalKg, 80);
    final exact = kgSolve(87.5, inv: {25: 1, 5: 1, 2.5: 1, 1.25: 1})!;
    expect(exact.perSide, [25, 5, 2.5, 1.25]);
    expect(exact.exact, isTrue);
  });

  test('decode drops sizes below the 0.25 minimum', () {
    expect(PlateConfig.decodeInventory('0.1:3,0.25:2'), {0.25: 2});
  });
}
