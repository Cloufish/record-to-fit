import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/units.dart';

void main() {
  test('units round-trip and format', () {
    expect(toDisplay(100, WeightUnit.lb), closeTo(220.46, 0.01));
    expect(toKg(225, WeightUnit.lb), closeTo(102.06, 0.01));
    expect(toDisplay(80, WeightUnit.kg), 80);
    expect(formatWeight(80, WeightUnit.kg), '80 kg');
    expect(formatWeight(82.5, WeightUnit.kg), '82.5 kg');
    expect(formatWeight(100, WeightUnit.lb), '220.5 lb');
  });
}
