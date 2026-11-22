import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/units.dart';
import 'package:record_to_fit/ui/progress/measurement_format.dart';

MeasurementType _type({required bool weight}) => MeasurementType(
  id: 1,
  name: weight ? 'Body weight' : 'Waist',
  unit: weight ? 'kg' : 'cm',
  isBodyWeight: weight,
  sortOrder: 0,
  active: true,
);

void main() {
  final weight = _type(weight: true);
  final waist = _type(weight: false);

  test('body weight converts in lb', () {
    expect(
      measurementToStored(weight, 220.5, WeightUnit.lb),
      closeTo(100, 0.05),
    );
    expect(
      formatNumber(measurementToDisplay(weight, 100, WeightUnit.lb)),
      '220.5',
    );
    expect(measurementUnitLabel(weight, WeightUnit.lb), 'lb');
  });

  test('cm types and kg are unchanged', () {
    expect(measurementToStored(waist, 85, WeightUnit.lb), 85);
    expect(measurementToDisplay(waist, 85, WeightUnit.lb), 85);
    expect(measurementUnitLabel(waist, WeightUnit.lb), 'cm');
    expect(measurementToStored(weight, 80, WeightUnit.kg), 80);
  });
}
